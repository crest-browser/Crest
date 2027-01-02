using CrestCore.Application;

namespace CrestCore.Contracts;

/// Window `WindowId` lets go of its recent tabs and shows what it did, since
/// the keyboard went elsewhere or the person clicked away.
public sealed record ReleaseHeldRecentTabs(Guid WindowId) : WindowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) =>
        turn.App.RecentTabHolds.Change(WindowId, turn, hold => hold.Cancel());

    #endregion
}
