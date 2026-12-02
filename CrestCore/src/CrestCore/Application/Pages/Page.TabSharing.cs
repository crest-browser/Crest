using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class Page {
    #region Variables

    private TabSharingSession[] tabSharingSessions = [];
    private IReadOnlyList<TabSharingSession> tabSharingSessionsView = Array.Empty<TabSharingSession>();
    private Dictionary<Guid, string> tabSharingRequestingDocuments = [];
    /// The captures the core asked to switch since the engine last reported,
    /// so one request waits for its report at a time. Never read by a view.
    private readonly HashSet<Guid> requestedTabSharingSwitches = [];
    private long tabSharingReportSequence;

    internal IReadOnlyList<TabSharingSession> TabSharingSessions => tabSharingSessionsView;

    #endregion

    #region Actions - Tab sharing

    /// Applies a validated complete report from this page's current engine.
    /// Equal and older snapshots cannot revive captures that already ended.
    internal bool ReconcileTabSharing(long sequence, IReadOnlyList<TabSharingSessionFact> facts) {
        if (sequence <= tabSharingReportSequence) return false;
        // Whatever the report says of a requested change, the request is over:
        // the engine started it, refused it, or the capture ended.
        requestedTabSharingSwitches.Clear();

        var previous = tabSharingSessions.ToDictionary(session => session.Id);
        var next = facts.Select(fact => {
            if (!previous.TryGetValue(fact.Id, out var old))
                return new TabSharingSession(fact.Id, Id, fact.SourcePageId, Revision: 1,
                    fact.CanSwitchSource, fact.PendingSwitch, fact.RequestingOrigin);
            var changed = old.SourcePageId != fact.SourcePageId || old.CanSwitchSource != fact.CanSwitchSource
                || old.PendingSwitch != fact.PendingSwitch || old.RequestingOrigin != fact.RequestingOrigin;
            return new TabSharingSession(fact.Id, Id, fact.SourcePageId, changed ? checked(old.Revision + 1) : old.Revision,
                fact.CanSwitchSource, fact.PendingSwitch, fact.RequestingOrigin);
        }).OrderBy(session => session.Id).ToArray();

        tabSharingReportSequence = sequence;
        var changedState = !tabSharingSessions.SequenceEqual(next);
        if (changedState) {
            tabSharingSessions = next;
            tabSharingSessionsView = next.Length == 0 ? Array.Empty<TabSharingSession>() : Array.AsReadOnly(next);
        }
        tabSharingRequestingDocuments = facts.ToDictionary(fact => fact.Id, fact => fact.RequestingDocumentId);
        return changedState;
    }

    /// A live session identity remains bound to the requesting document that
    /// created it, even while Chromium replaces its indicator.
    internal bool MatchesTabSharingDocuments(IReadOnlyList<TabSharingSessionFact> facts) =>
        facts.All(fact => !tabSharingRequestingDocuments.TryGetValue(fact.Id, out var documentId)
            || documentId == fact.RequestingDocumentId);

    /// Clears captures owned by this document. The report sequence remains
    /// so a delayed snapshot cannot restore a capture from the prior document.
    internal bool ClearTabSharingSessions() {
        requestedTabSharingSwitches.Clear();
        if (tabSharingSessions.Length == 0) return false;
        tabSharingSessions = [];
        tabSharingSessionsView = Array.Empty<TabSharingSession>();
        tabSharingRequestingDocuments.Clear();
        return true;
    }

    /// Whether the person may ask this capture to share another tab now: one
    /// request waits for the engine's report at a time.
    internal bool RequestsTabShareSwitch(Guid sessionId) => requestedTabSharingSwitches.Add(sessionId);

    /// Clears captures when this page moves to a different engine instance.
    internal bool ResetTabSharingForRehost() {
        var changed = ClearTabSharingSessions();
        tabSharingReportSequence = 0;
        return changed;
    }

    /// Changes references to a page that can no longer be used as a live
    /// source or destination, keeping unrelated captures intact.
    internal bool ForgetTabSharingPage(Guid pageId) {
        var next = tabSharingSessions.Select(session => {
            var source = session.SourcePageId == pageId ? null : session.SourcePageId;
            var pending = session.PendingSwitch is { DestinationPageId: var destination } attempt && destination == pageId
                ? attempt with { DestinationPageId = null }
                : session.PendingSwitch;
            return source == session.SourcePageId && pending == session.PendingSwitch
                ? session
                : session with { SourcePageId = source, PendingSwitch = pending, Revision = checked(session.Revision + 1) };
        }).ToArray();
        if (tabSharingSessions.SequenceEqual(next)) return false;
        tabSharingSessions = next;
        tabSharingSessionsView = next.Length == 0 ? Array.Empty<TabSharingSession>() : Array.AsReadOnly(next);
        return true;
    }

    /// Clears the report watermark when the engine that owned this runtime
    /// session unregisters.
    internal bool ClearTabSharingForEngine() {
        var changed = ClearTabSharingSessions();
        tabSharingReportSequence = 0;
        return changed;
    }

    #endregion
}
