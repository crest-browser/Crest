using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class Page {
    #region Variables

    private TabSharingSession[] tabSharingSessions = [];
    private IReadOnlyList<TabSharingSession> tabSharingSessionsView = Array.Empty<TabSharingSession>();
    /// The pages that capture this one as a tab now, ordered and distinct.
    private Guid[] tabSharingSharedBy = [];
    private TabSharingPageFacts tabSharingFacts = TabSharingPageFacts.None;
    private Dictionary<Guid, string> tabSharingRequestingDocuments = [];
    /// The captures the core asked to switch since the engine last reported,
    /// so one request waits for its report at a time. Never read by a view.
    private readonly HashSet<Guid> requestedTabSharingSwitches = [];
    private long tabSharingReportSequence;

    internal IReadOnlyList<TabSharingSession> TabSharingSessions => tabSharingSessionsView;

    /// What tab sharing the page takes part in, as its engine reported it.
    internal TabSharingPageFacts TabSharing => tabSharingFacts;

    #endregion

    #region Actions - Tab sharing

    /// Applies a validated complete report from this page's current engine.
    /// Equal and older snapshots cannot revive captures that already ended.
    internal bool ReconcileTabSharing(long sequence, IReadOnlyList<TabSharingSessionFact> facts) {
        if (sequence <= tabSharingReportSequence) return false;
        // Whatever the report says of a requested change, the request is over:
        // the engine started it, refused it, or the capture ended. The offer
        // returns even when the capture keeps the source it had, so the report
        // publishes whenever a request was waiting.
        var settled = requestedTabSharingSwitches.Count > 0;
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
            ApplyTabSharingSessions();
        }
        tabSharingRequestingDocuments = facts.ToDictionary(fact => fact.Id, fact => fact.RequestingDocumentId);
        if (settled && !changedState) ApplyTabSharingFacts();
        return changedState || settled;
    }

    /// The pages that capture this one as a tab now, as the pages that run
    /// those captures report them. Answers whether the list changed.
    internal bool ReconcileSharedBy(IReadOnlyList<Guid> capturingPageIds) {
        if (tabSharingSharedBy.SequenceEqual(capturingPageIds)) return false;
        tabSharingSharedBy = capturingPageIds.ToArray();
        ApplyTabSharingFacts();
        return true;
    }

    /// A live session identity remains bound to the requesting document that
    /// created it, even while Chromium replaces its indicator.
    internal bool MatchesTabSharingDocuments(IReadOnlyList<TabSharingSessionFact> facts) =>
        facts.All(fact => !tabSharingRequestingDocuments.TryGetValue(fact.Id, out var documentId)
            || documentId == fact.RequestingDocumentId);

    /// Clears captures owned by this document. The report sequence remains
    /// so a delayed snapshot cannot restore a capture from the prior document.
    internal bool ClearTabSharingSessions() {
        var settled = requestedTabSharingSwitches.Count > 0;
        requestedTabSharingSwitches.Clear();
        if (tabSharingSessions.Length == 0) {
            if (settled) ApplyTabSharingFacts();
            return settled;
        }
        tabSharingSessions = [];
        ApplyTabSharingSessions();
        tabSharingRequestingDocuments.Clear();
        return true;
    }

    /// Whether the person may ask this capture to share another tab now: one
    /// request waits for the engine's report at a time. Asking withdraws the
    /// Space's offer until that report, so the facts a view reads change here.
    internal bool BeginTabShareSwitch(Guid sessionId) {
        if (!requestedTabSharingSwitches.Add(sessionId)) return false;
        ApplyTabSharingFacts();
        return true;
    }

    /// Whether a switch this page's capture asked for waits for the engine's
    /// report, which offers no second one until it arrives.
    internal bool AwaitsTabSharingReport(Guid sessionId) => requestedTabSharingSwitches.Contains(sessionId);

    /// Clears captures when this page moves to a different engine instance.
    internal bool ResetTabSharingForRehost() {
        var changed = ClearTabSharingSessions();
        changed |= ReconcileSharedBy([]);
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
        ApplyTabSharingSessions();
        return true;
    }

    /// Clears the report watermark when the engine that owned this runtime
    /// session unregisters.
    internal bool ClearTabSharingForEngine() {
        var changed = ClearTabSharingSessions();
        changed |= ReconcileSharedBy([]);
        tabSharingReportSequence = 0;
        return changed;
    }

    #endregion

    #region Actions - Tab sharing facts

    private void ApplyTabSharingSessions() {
        tabSharingSessionsView = tabSharingSessions.Length == 0 ? Array.Empty<TabSharingSession>() : Array.AsReadOnly(tabSharingSessions);
        ApplyTabSharingFacts();
    }

    /// Keeps the facts a view reads one record, rebuilt whenever any part
    /// changes, so two reads of the same state compare equal.
    private void ApplyTabSharingFacts() {
        IReadOnlyList<Guid> awaits = requestedTabSharingSwitches.Count == 0
            ? Array.Empty<Guid>()
            : Array.AsReadOnly(requestedTabSharingSwitches.OrderBy(id => id).ToArray());
        tabSharingFacts = tabSharingSessionsView.Count == 0 && tabSharingSharedBy.Length == 0 && awaits.Count == 0
            ? TabSharingPageFacts.None
            : new TabSharingPageFacts(tabSharingSessionsView,
                tabSharingSharedBy.Length == 0 ? Array.Empty<Guid>() : Array.AsReadOnly(tabSharingSharedBy), awaits);
    }

    #endregion
}
