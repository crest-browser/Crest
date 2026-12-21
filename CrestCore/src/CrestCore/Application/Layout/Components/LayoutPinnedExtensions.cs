using CrestCore.Contracts;

namespace CrestCore.Application;

/// The extensions the Space pinned, a cell each, which leave the row with
/// nothing in their place where it runs out of room.
internal sealed class LayoutPinnedExtensions(LayoutPiece piece) : LayoutComponent(piece) {
    #region Actions - Sizing

    /// The cells it holds: a unit's each across a bar, a row or a corner and
    /// down a rail, and rows of its columns down a wide side.
    public override int? CellsHeld(DeviceLayout layout, LayoutEditFacts facts) {
        var side = layout.Regions.FirstOrDefault(region =>
            region.Edge.IsSide && region.Items.Any(item => item is LayoutPiece held && held.Id == Piece.Id));
        if (side is null || side.IsRail) return Piece.Units;
        return Piece.Units * CellsPerRow(Piece.Breadth, side.Extent, facts);
    }

    #endregion

    #region Actions - Standing Down a Side

    /// A cell for each extension it holds or the Space pinned: down a rail
    /// one above the other, and down a wide side in rows of its columns,
    /// the columns' gap apart.
    protected override double StandingHeight(bool inRail, int columns, LayoutColumnFacts facts) {
        if (inRail) return LayoutPieceKind.Span(Math.Max(Math.Max(1, Piece.Units), facts.ExtensionPins));
        var perRow = Math.Max(1, columns);
        var rows = Math.Max(Math.Max(1, Piece.Units), (facts.ExtensionPins + perRow - 1) / perRow);
        return rows * LayoutPieceKind.UnitPoints + (rows - 1) * facts.ColumnGap;
    }

    #endregion

    #region Actions - Measuring Across

    /// A cell for each pinned extension.
    protected override int CellsAcross(int pinCount, int extensionPins) => extensionPins;

    #endregion

    #region Actions - Reaching Along Its Line

    /// How far `cells` pinned extensions reach as they measure themselves:
    /// nowhere for none; across a bar or a row, as far as it measures across
    /// for them, the room its size keeps or a cell for each past it; down a
    /// rail, a cell each.
    public override double Reach(LayoutForm form, LayoutGridFacts grid, int lines, int cells) {
        if (cells <= 0) return 0;
        return form.IsAcross
            ? AcrossMeasure(grid, lines, pinCount: 0, extensionPins: cells).Full
            : LayoutPieceKind.Span(cells);
    }

    #endregion

    #region Actions - Sizing Where It Draws

    /// The room its pins take, which they measure themselves: the room its
    /// size keeps while the Space has any, more for more.
    protected override bool SizesToContent => true;

    #endregion

    #region Actions - Resizing

    /// Down a wide side, its rows of cells stand the columns' spacing apart.
    protected override LayoutSteps? ColumnSteps(LayoutResizeFacts facts) =>
        facts.Across is { } across ? new(LayoutPieceKind.UnitPoints + across.Gap, across.Gap, 0) : null;

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.UnitPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
