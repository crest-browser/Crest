using CrestCore.Application;

namespace CrestCore.Contracts;

/// Shows a native document in the requested Space. Find or create it in the
/// same turn so simultaneous requests cannot each open their own Settings.
/// A late request for a replaced profile cannot reach the new one.
public sealed record ShowNativeTab(Guid WindowId, Guid SpaceId, Guid ProfileId, NativeView View, Guid? AfterTabId = null) : WindowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) {
        ArgumentNullException.ThrowIfNull(View);
        var window = device.Opened(WindowId);
        var workspace = device.Workspace(window.WorkspaceId);
        if (Device.Available(workspace.Current, SpaceId) is not { } space || space.ProfileId != ProfileId || workspace.IsLocked(space)) return;
        var existing = View.OpensOnce ? space.Tabs.FirstOrDefault(tab => tab.NativeView == View) : null;
        var id = existing?.Id ?? turn.Ids.Next();
        if (existing is not null) {
            new ShowTab(WindowId, SpaceId, id).Apply(device, turn);
        } else {
            var open = new OpenTab(window.WorkspaceId, WindowId, SpaceId, id, new(null, View, null), View.Placement,
                AfterTabId, Shows: true, TabOpening.Beside);
            workspace.Handle(open, turn.Now, turn.Ids, turn.Pages);
        }
        turn.Changes.Publish(new NativeTabShown(WindowId, SpaceId, id, View));
    }

    #endregion
}

/// Identifies the document the caller may address, including when it was already shown.
public sealed record NativeTabShown(Guid WindowId, Guid SpaceId, Guid TabId, NativeView View) : Change;
