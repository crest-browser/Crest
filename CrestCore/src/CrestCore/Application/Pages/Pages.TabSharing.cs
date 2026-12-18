using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class Pages {
    #region Static Variables

    /// The only origin whose capture may share another tab: Meet, and only
    /// Meet. A frame inside Meet reports this origin too, while a lookalike
    /// host spells a different one, since origins compare whole.
    internal static readonly SiteOrigin MeetOrigin = new("https", "meet.google.com", 443);

    #endregion

    #region Actions - Tab sharing

    /// Validates a complete engine snapshot before applying any part of it.
    /// Unmapped pages become null references; a mapped page must belong to
    /// this engine and the capturer's profile.
    internal void ReportTabSharing(Engine engine, Page capturer, long sequence,
        IReadOnlyList<TabSharingSessionFact> reported, ChangeFeed changes) {
        if (capturer.Phase != PagePhase.Live || sequence <= 0 || reported is null
            || !capturer.MatchesTabSharingDocuments(reported)) return;

        var ids = new HashSet<Guid>();
        var attemptIds = new HashSet<Guid>();
        var facts = new List<TabSharingSessionFact>(reported.Count);
        foreach (var fact in reported) {
            if (fact is null || fact.Id == Guid.Empty || !ids.Add(fact.Id) || fact.CapturingPageId != capturer.Id
                || fact.PendingSwitch is { Id: var attemptId } && (attemptId == Guid.Empty || !attemptIds.Add(attemptId))
                || fact.PendingSwitch is not null && fact.CanSwitchSource
                || string.IsNullOrWhiteSpace(fact.RequestingDocumentId)
                || fact.RequestingOrigin is { IsValid: false }) return;

            if (!TryMapTabSharingPage(fact.SourcePageId, engine, capturer.ProfileId, out var source)
                || !TryMapTabSharingPage(fact.PendingSwitch?.DestinationPageId, engine, capturer.ProfileId, out var destination))
                return;

            facts.Add(fact with {
                SourcePageId = source,
                PendingSwitch = fact.PendingSwitch is { } attempt ? attempt with { DestinationPageId = destination } : null
            });
        }

        var changed = capturer.ReconcileTabSharing(sequence, facts);
        var participation = ReconcileTabSharingParticipation(engine, changes, [capturer.Id]);
        if (changed || participation.Contains(capturer.Id)) changes.Publish(new PageChanged(capturer.State));
    }

    /// Rebuilds the pages of `page`'s engine that share it as a tab, after
    /// `page` ended the captures it ran and nothing else reported them; the
    /// page has its own change queued already.
    internal void ReconcileTabSharing(Page page, ChangeFeed changes) =>
        ReconcileTabSharingParticipation(page.Engine, changes, [page.Id]);

    /// Rebuilds every live page's participation on each of `engines`.
    private void ReconcileTabSharingParticipation(IEnumerable<Engine> engines, ChangeFeed changes,
        IReadOnlyList<Guid>? published = null) {
        foreach (var engine in engines) ReconcileTabSharingParticipation(engine, changes, published);
    }

    /// Recomputes the pages that share each live page of `engine` as a tab,
    /// from the sessions those pages' capturers report, and publishes one
    /// page change for each page whose list differs from what it held. The
    /// index is rebuilt, never patched, so a page that lost its capturer can
    /// not stay shared.
    private HashSet<Guid> ReconcileTabSharingParticipation(Engine engine, ChangeFeed changes, IReadOnlyList<Guid>? published = null) {
        var capturers = new Dictionary<Guid, SortedSet<Guid>>();
        var live = open.Values.Where(page => ReferenceEquals(page.Engine, engine) && page.Phase == PagePhase.Live).ToArray();
        foreach (var page in live)
            foreach (var session in page.TabSharingSessions)
                if (session.SourcePageId is { } source) {
                    if (!capturers.TryGetValue(source, out var capturing)) capturers[source] = capturing = [];
                    capturing.Add(page.Id);
                }
        var changed = new HashSet<Guid>();
        foreach (var page in live)
            if (page.ReconcileSharedBy(capturers.TryGetValue(page.Id, out var capturing) ? capturing.ToArray() : [])) {
                changed.Add(page.Id);
                if (published?.Contains(page.Id) != true) changes.Publish(new PageChanged(page.State));
            }
        return changed;
    }

    /// Clears sessions and page references invalidated by a page's document
    /// or renderer ending. A source reload does not call this method.
    internal void ForgetTabSharingPage(Guid pageId, ChangeFeed changes, bool clearCapturer) {
        var published = new List<Guid>();
        var engines = new HashSet<Engine>();
        foreach (var page in open.Values.Where(page => page.Id != pageId).ToArray())
            if (page.ForgetTabSharingPage(pageId)) {
                changes.Publish(new PageChanged(page.State));
                published.Add(page.Id);
                engines.Add(page.Engine);
            }
        if (clearCapturer && Hosted(pageId) is { } capturer && capturer.ClearTabSharingSessions()) {
            changes.Publish(new PageChanged(capturer.State));
            published.Add(capturer.Id);
            engines.Add(capturer.Engine);
        }
        if (Hosted(pageId) is { } forgotten) engines.Add(forgotten.Engine);
        ReconcileTabSharingParticipation(engines, changes, published);
    }

    /// Removes references to pages that are leaving together, publishing one
    /// page change for each surviving capturer that loses any relationship.
    internal void ForgetTabSharingPages(IReadOnlySet<Guid> pageIds, ChangeFeed changes) {
        var published = new List<Guid>();
        var engines = new HashSet<Engine>();
        // The pages that leave take the captures they ran with them, so no
        // surviving page stays shared by a capture that ends. A page going
        // away publishes no change of its own.
        foreach (var pageId in pageIds) {
            published.Add(pageId);
            if (Hosted(pageId) is { } leaving) {
                leaving.ClearTabSharingSessions();
                engines.Add(leaving.Engine);
            }
        }
        foreach (var page in open.Values.Where(page => !pageIds.Contains(page.Id)).ToArray()) {
            var changed = false;
            foreach (var pageId in pageIds) changed |= page.ForgetTabSharingPage(pageId);
            if (changed) {
                changes.Publish(new PageChanged(page.State));
                published.Add(page.Id);
                engines.Add(page.Engine);
            }
        }
        ReconcileTabSharingParticipation(engines, changes, published);
    }

    /// Clears every session involving the engine before its registration is
    /// removed, while pages themselves remain owned by their workspaces.
    internal void ForgetTabSharingEngine(Engine engine, ChangeFeed changes) {
        var affected = open.Values.Where(page => ReferenceEquals(page.Engine, engine)).ToArray();
        foreach (var page in affected)
            if (page.ClearTabSharingForEngine()) changes.Publish(new PageChanged(page.State));
        ForgetTabSharingPages(affected.Select(page => page.Id).ToHashSet(), changes);
    }

    /// Drops all runtime capture facts when the application is disposed.
    internal void ClearTabSharing() {
        foreach (var page in open.Values) page.ClearTabSharingForEngine();
    }

    /// Asks the engine that hosts a running capture to share `destinationPageId`
    /// instead. Only a request every rule allows reaches the engine, and even
    /// then the capture keeps the source it shares until the engine reports
    /// the new one, so nothing here publishes a change.
    internal void RequestTabShareSwitch(Guid capturingPageId, Guid sessionId, long revision, Guid destinationPageId,
        Guid windowId, PageTurn turn) {
        var capturer = Hosted(capturingPageId);
        if (capturer is null || capturer.Phase != PagePhase.Live
            || capturer.TabSharingSessions.FirstOrDefault(candidate => candidate.Id == sessionId) is not { } session)
            throw new Rejected(new UnknownTabSharingSession(capturingPageId, sessionId));
        if (session.Revision != revision)
            throw new Rejected(new StaleTabSharingSession(capturingPageId, sessionId, revision, session.Revision));
        if (session.PendingSwitch is not null) throw new Rejected(new TabSharingChangePending(capturingPageId, sessionId));
        if (!session.CanSwitchSource) throw new Rejected(new TabSharingSourceFixed(capturingPageId, sessionId));
        if (session.RequestingOrigin != MeetOrigin) throw new Rejected(new TabSharingNotByMeet(capturingPageId));
        device.RefuseLockedProfile(capturer.ProfileId);
        if (device.Opened(windowId).WorkspaceId != capturer.WorkspaceId)
            throw new Rejected(new WindowNotOpen(windowId));
        var destination = Hosted(destinationPageId);
        if (destination is null || destination.Phase != PagePhase.Live
            || !ReferenceEquals(destination.Engine, capturer.Engine))
            throw new Rejected(new TabSharingDestinationUnavailable(destinationPageId));
        if (destination.WorkspaceId != capturer.WorkspaceId || destination.SpaceId != capturer.SpaceId
            || destination.ProfileId != capturer.ProfileId)
            throw new Rejected(new TabSharingDestinationOutsideSpace(destinationPageId, capturer.SpaceId));
        if (destinationPageId == capturingPageId || destinationPageId == session.SourcePageId)
            throw new Rejected(new TabSharingDestinationIsShared(destinationPageId));
        if (MeetCaptures(capturer.WorkspaceId, capturer.SpaceId, capturer.ProfileId).Count() != 1)
            throw new Rejected(new AmbiguousTabSharingSessions(capturer.SpaceId));
        if (!capturer.BeginTabShareSwitch(sessionId))
            throw new Rejected(new TabSharingChangePending(capturingPageId, sessionId));
        // The offer withdraws now rather than at the engine's next report, so
        // the sidebars that drew it ask again.
        turn.Changes.Publish(new PageChanged(capturer.State));
        turn.Issue(capturer.Engine, new SwitchSharedTabSource(capturer.Id, session.Id, destinationPageId));
    }

    /// The capture a window may ask to share another tab in `spaceId` of
    /// `workspaceId`, with the pages it may share instead. None when that
    /// Space runs no capture that could switch, one whose profile a locked
    /// Space holds, one where more than one capture could, and one whose
    /// capture already asked for a switch its engine has yet to report.
    internal SharedTabSwitchOptions SwitchableTabShare(Guid workspaceId, Guid spaceId) {
        if (device.Workspace(workspaceId).Current.ViewedSpace(spaceId) is not { } space
            || device.LockedSpace(space.ProfileId) is not null) return SharedTabSwitchOptions.None;
        var captures = MeetCaptures(workspaceId, spaceId, space.ProfileId).ToArray();
        if (captures.Length != 1) return SharedTabSwitchOptions.None;
        var (capturer, session) = captures[0];
        if (session is not { CanSwitchSource: true, PendingSwitch: null } || capturer.AwaitsTabSharingReport(session.Id))
            return SharedTabSwitchOptions.None;
        return new(capturer.Id, session.Id, session.Revision,
            DestinationsFor(capturer, session).Select(page => page.Id).ToArray());
    }

    /// The switch a menu row for `destinationPageId` asks for now, in the window
    /// the person acted in: the capture and revision the Space offers, for the
    /// page the tab holds. Null when that offer names no such page, so a row
    /// drawn from an offer the person no longer sees sends nothing.
    internal SwitchSharedTab? TabShareSwitch(Guid workspaceId, Guid spaceId, Guid windowId, Guid destinationPageId) {
        var offer = SwitchableTabShare(workspaceId, spaceId);
        return offer.CapturingPageId is { } capturing && offer.SessionId is { } session
            && offer.Destinations.Contains(destinationPageId)
                ? new SwitchSharedTab(capturing, session, offer.Revision, destinationPageId, windowId)
                : null;
    }

    /// The captures of one Space and profile whose requesting document is
    /// Meet, which are the only ones a switch may change.
    private IEnumerable<(Page Capturer, TabSharingSession Session)> MeetCaptures(Guid workspaceId, Guid spaceId, Guid profileId) =>
        open.Values.Where(page => page.WorkspaceId == workspaceId && page.SpaceId == spaceId && page.ProfileId == profileId
                && page.Phase == PagePhase.Live)
            .SelectMany(page => page.TabSharingSessions.Select(session => (Capturer: page, Session: session)))
            .Where(capture => capture.Session.RequestingOrigin == MeetOrigin);

    /// The pages a capture may share instead: live pages of its engine, Space
    /// and profile that a tab holds, other than the capture itself and the tab
    /// it shares. A page no tab holds, as a Quick Window's or a Peek's, has no
    /// row that could offer it.
    private IEnumerable<Page> DestinationsFor(Page capturer, TabSharingSession session) =>
        open.Values.Where(page => page.Phase == PagePhase.Live && page.TabId is not null
                && ReferenceEquals(page.Engine, capturer.Engine)
                && page.WorkspaceId == capturer.WorkspaceId && page.SpaceId == capturer.SpaceId
                && page.ProfileId == capturer.ProfileId && page.Id != capturer.Id && page.Id != session.SourcePageId)
            .OrderBy(page => page.Id);

    private bool TryMapTabSharingPage(Guid? pageId, Engine engine, Guid profileId, out Guid? mapped) {
        mapped = null;
        if (pageId is not { } id) return true;
        if (Hosted(id) is not { } page) return true;
        if (!ReferenceEquals(page.Engine, engine) || page.ProfileId != profileId || page.Phase != PagePhase.Live) return false;
        mapped = id;
        return true;
    }

    #endregion
}
