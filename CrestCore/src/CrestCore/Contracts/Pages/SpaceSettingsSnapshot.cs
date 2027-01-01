namespace CrestCore.Contracts;

/// Where the page asks for the menu of a saved site permission.
[PagePayload]
public sealed record SpacePermissionMenuRequest(Guid RecordId, double X, double Y);
