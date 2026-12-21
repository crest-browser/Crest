using CrestCore.Contracts;

namespace CrestCore.Application;

/// Empty room that pushes pieces apart and moves the window, which a row
/// gives up before anything else.
internal sealed class LayoutFlexibleSpace(LayoutPiece piece) : LayoutComponent(piece) {
    #region Variables

    public override LayoutSqueeze Squeeze => LayoutSqueeze.Vanishes;

    #endregion

    #region Actions - Standing Down a Side

    /// Down a rail it always grows into what the rail leaves.
    public override bool GrowsDown(bool inRail) => inRail || base.GrowsDown(inRail);

    /// It always takes the room its row leaves.
    protected override bool GrowsAcrossRow => true;

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) => Placed(slot, slot.Given, radius: 0);

    #endregion
}
