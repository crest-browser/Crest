namespace CrestCore.Contracts;

/// A source change the engine has requested but has not yet confirmed.
public sealed record TabSharingAttempt(Guid Id, Guid? DestinationPageId);

/// One live tab capture owned by its requesting page. This is runtime state
/// only and never enters a saved or synced session.
public sealed record TabSharingSession(Guid Id, Guid CapturingPageId, Guid? SourcePageId, long Revision,
    bool CanSwitchSource, TabSharingAttempt? PendingSwitch, SiteOrigin? RequestingOrigin);

/// The engine's current facts for one tab capture. The core assigns the
/// revision and resolves page ownership before exposing it to views.
public sealed record TabSharingSessionFact(Guid Id, Guid CapturingPageId, Guid? SourcePageId, bool CanSwitchSource,
    TabSharingAttempt? PendingSwitch, SiteOrigin? RequestingOrigin, string RequestingDocumentId);
