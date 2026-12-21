using CrestCore.Contracts;

namespace CrestCore.Application;

/// The extensions the Space pinned, a cell each, which leave the row with
/// nothing in their place where it runs out of room.
internal sealed class LayoutPinnedExtensions(LayoutPiece piece) : LayoutComponent(piece) {
    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.UnitPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
