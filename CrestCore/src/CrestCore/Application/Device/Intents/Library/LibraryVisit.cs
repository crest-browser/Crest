using CrestCore.Application;

namespace CrestCore.Contracts;

/// Identifies exactly one version of the view a window presented. A delayed
/// result or confirmation cannot follow an edit, even back to identical text.
public sealed record LibraryVisit(Guid WindowId, Guid ViewId, int Revision) {
    #region Actions - Reading

    internal (Guid WorkspaceId, LibraryDraft Draft, WindowLibrary Library)? Current(Device device) {
        lock (device.Gate) {
            var window = device.OpenWindow(WindowId);
            if (window?.Library.Current is not { } draft || draft.Visit != this) return null;
            return (window.WorkspaceId, draft, window.Library);
        }
    }

    internal LibraryDraft? Shown(Device device, Guid workspaceId, Guid spaceId, UtilitySurface surface) =>
        Current(device) is { } view && view.WorkspaceId == workspaceId &&
        view.Draft.SpaceId == spaceId && view.Draft.Surface == surface ? view.Draft : null;

    #endregion
}
