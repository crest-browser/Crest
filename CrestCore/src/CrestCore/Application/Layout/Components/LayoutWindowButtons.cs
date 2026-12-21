using CrestCore.Contracts;

namespace CrestCore.Application;

/// The window's close, minimize and zoom buttons, which stand where the
/// system draws them and never give way.
internal sealed class LayoutWindowButtons(LayoutPiece piece) : LayoutComponent(piece) {
    #region Variables

    public override LayoutSqueeze Squeeze => LayoutSqueeze.Keeps;

    #endregion

    #region Actions - Standing Down a Side

    /// A cell tall, as a row of buttons is.
    protected override double StandingHeight(bool inRail, int columns, LayoutColumnFacts facts) => LayoutPieceKind.UnitPoints;

    public override double LeastColumnHeight(double height, bool inRail, double tabRowPitch) => height;

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) => Placed(slot, slot.Given, radius: 0);

    #endregion
}
