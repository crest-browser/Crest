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

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.UnitPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
