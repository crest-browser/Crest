using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class Pages {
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

        if (capturer.ReconcileTabSharing(sequence, facts)) changes.Publish(new PageChanged(capturer.State));
    }

    /// Clears sessions and page references invalidated by a page's document
    /// or renderer ending. A source reload does not call this method.
    internal void ForgetTabSharingPage(Guid pageId, ChangeFeed changes, bool clearCapturer) {
        foreach (var page in open.Values.Where(page => page.Id != pageId).ToArray())
            if (page.ForgetTabSharingPage(pageId)) changes.Publish(new PageChanged(page.State));
        if (clearCapturer && Hosted(pageId) is { } capturer && capturer.ClearTabSharingSessions())
            changes.Publish(new PageChanged(capturer.State));
    }

    /// Removes references to pages that are leaving together, publishing one
    /// page change for each surviving capturer that loses any relationship.
    internal void ForgetTabSharingPages(IReadOnlySet<Guid> pageIds, ChangeFeed changes) {
        foreach (var page in open.Values.Where(page => !pageIds.Contains(page.Id)).ToArray()) {
            var changed = false;
            foreach (var pageId in pageIds) changed |= page.ForgetTabSharingPage(pageId);
            if (changed) changes.Publish(new PageChanged(page.State));
        }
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
