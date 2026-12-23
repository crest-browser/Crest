using CrestCore.Application;

namespace CrestCore.Contracts;

/// The keys this device's platform keeps for itself, in catalog order.
public sealed record ListFixedShortcuts : Query<FixedShortcutList> {
    #region Actions - Answering

    internal override FixedShortcutList Answer(CrestApp app) => new([
        .. FixedShortcut.All.Where(shortcut => shortcut.Keys(app.Device.Platform) is not null)
            .Select(shortcut => new FixedShortcutBinding(shortcut, KeyCap.Of(shortcut.Keys(app.Device.Platform)!, app.Device.Platform)))
    ]);

    #endregion
}
