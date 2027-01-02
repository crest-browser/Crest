using CrestCore.Application;

namespace CrestCore.Contracts;

/// The modifiers down now, while window `WindowId` holds its recent tabs.
/// Without all of the held ones the window shows the highlighted tab.
public sealed record ChangeHeldRecentTabsModifiers(Guid WindowId, ShortcutModifiers Down) : WindowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) =>
        turn.App.RecentTabHolds.Change(WindowId, turn, hold => hold.Hold(Down));

    #endregion
}
