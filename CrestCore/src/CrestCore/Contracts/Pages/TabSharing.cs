namespace CrestCore.Contracts;

/// A source change the engine has requested but has not yet confirmed.
public sealed record TabSharingAttempt(Guid Id, Guid? DestinationPageId);

/// One live tab capture owned by its requesting page. This is runtime state
/// only and never enters a saved or synced session.
public sealed record TabSharingSession(Guid Id, Guid CapturingPageId, Guid? SourcePageId, long Revision,
    bool CanSwitchSource, TabSharingAttempt? PendingSwitch, SiteOrigin? RequestingOrigin);

/// What tab sharing a page takes part in: the captures its engine reports it
/// runs, the pages that share it as a tab, and the sessions whose switch the
/// core asked for and the engine has not answered yet. A view reads the last
/// one because it withdraws the Space's offer until the answer arrives.
/// Runtime only.
public sealed record TabSharingPageFacts(IReadOnlyList<TabSharingSession> Sessions, IReadOnlyList<Guid> SharedByPageIds,
    IReadOnlyList<Guid> AwaitsSwitch) {
    #region Static Variables

    internal static TabSharingPageFacts None { get; } = new([], [], []);

    #endregion
}

/// The running capture a Space may ask to share another tab, and the pages it
/// may share instead. Every field is null or empty when the Space runs no
/// capture it may switch.
public sealed record SharedTabSwitchOptions(Guid? CapturingPageId, Guid? SessionId, long Revision,
    IReadOnlyList<Guid> Destinations) {
    #region Static Variables

    internal static readonly SharedTabSwitchOptions None = new(null, null, 0, []);

    #endregion
}

/// The engine's current facts for one tab capture. The core assigns the
/// revision and resolves page ownership before exposing it to views.
public sealed record TabSharingSessionFact(Guid Id, Guid CapturingPageId, Guid? SourcePageId, bool CanSwitchSource,
    TabSharingAttempt? PendingSwitch, SiteOrigin? RequestingOrigin, string RequestingDocumentId);
