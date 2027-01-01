namespace CrestCore.Contracts;

/// The system folder picker keeps its bookmark on the host. Only the folder's display name goes to Settings.
[PagePayload]
public sealed record SpaceBrowsingSnapshot(Guid SpaceId, string? FolderName, string? FolderError);

/// The lock method this device offers and the saved decisions visible in the authorized Space.
[PagePayload]
public sealed record SpacePrivacySnapshot(string LockTitle, bool RequiresAuthentication, bool Updating,
    IReadOnlyList<SitePermissionRecordState> Records);

[PagePayload]
public sealed record SpacePermissionMenuRequest(Guid RecordId, double X, double Y);
