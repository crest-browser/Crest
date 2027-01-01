using CrestCore.Application;

namespace CrestCore.Contracts;

/// The person pressed the keys of `Command`, one of the two Most Recent Tab
/// commands, in window `WindowId`: it holds its recent tabs until they are let
/// go, and `HeldRecentTabsChanged` says what it shows of them. `LayoutDirection`
/// is the way the window reads, which the arrows follow. Publishes nothing
/// when nothing is held, as while the person shows no recent tabs or the keys
/// hold no modifier but Shift; the command then runs as it does from a menu.
public sealed record HoldRecentTabs(Guid WindowId, BrowserCommand Command, InterfaceLayoutDirection LayoutDirection) : WindowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) =>
        turn.App.RecentTabHolds.Begin(WindowId, Command, LayoutDirection, turn);

    #endregion
}
