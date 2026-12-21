using CrestCore.Contracts;

namespace CrestCore.Application;

/// The shown Space as a field that grows into a list of every Space, or a
/// crest in a cell down a rail.
internal sealed class LayoutSpaceSelector(LayoutPiece piece) : LayoutComponent(piece) {
    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) {
        var height = slot.Form.IsRail ? LayoutPieceKind.UnitPoints : LayoutPieceKind.FieldPoints;
        return Placed(slot, slot.Given.CenteredDown(height), radius: slot.ChipRadius);
    }

    #endregion
}
