using CrestCore.Contracts;

namespace CrestCore.Application;

/// The address field: a field as tall as a row's fields, wide enough for
/// the buttons it holds beyond its least width.
internal sealed class LayoutAddressField(LayoutPiece piece) : LayoutComponent(piece) {
    #region Variables

    /// The least width, widened for each button it holds in view beyond the
    /// first, in whole designed columns.
    public override double LeastWidth {
        get {
            var kept = Piece.Holds?.Count(held => !held.ShowsOnHover) ?? 0;
            if (kept <= 1) return Kind.MinimumWidth;
            var gap = LayoutGrid.DesignedGap;
            var columns = LayoutGrid.Columns(reaching: Kind.MinimumWidth + (kept - 1) * HeldButtonReach, gap);
            return columns * LayoutGrid.DesignedColumn + (columns - 1) * gap;
        }
    }

    #endregion

    #region Actions - Standing Down a Side

    /// A field tall down a wide side, and a cell down a rail.
    protected override double StandingHeight(bool inRail, int columns, LayoutColumnFacts facts) =>
        inRail ? LayoutPieceKind.UnitPoints : LayoutPieceKind.FieldPoints;

    public override double LeastColumnHeight(double height, bool inRail, double tabRowPitch) => height;

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Given.CenteredDown(LayoutPieceKind.FieldPoints), radius: slot.ChipRadius);

    #endregion
}
