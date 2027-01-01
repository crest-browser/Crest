using CrestCore.Application;

namespace CrestCore.Contracts;

/// The pointer moved over the item at `Index` of the recent tabs window
/// `WindowId` holds, or pressed it when `Chooses`, which ends the hold on it.
public sealed record HighlightHeldRecentTab(Guid WindowId, int Index, bool Chooses) : WindowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) => turn.App.RecentTabHolds.Change(WindowId, turn, hold => {
        if (Chooses) hold.Choose(Index);
        else hold.Highlight(Index);
    });

    #endregion
}
