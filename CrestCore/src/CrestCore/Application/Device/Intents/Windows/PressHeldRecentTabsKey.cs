using CrestCore.Application;

namespace CrestCore.Contracts;

/// A key went down while window `WindowId` holds its recent tabs: `Keys` with
/// every modifier down with it, again and again while `IsRepeat`. It moves the
/// highlight, chooses, closes or cancels, or does nothing.
public sealed record PressHeldRecentTabsKey(Guid WindowId, KeyCombination Keys, bool IsRepeat) : WindowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) =>
        turn.App.RecentTabHolds.Change(WindowId, turn, hold => hold.Press(Keys, IsRepeat));

    #endregion
}
