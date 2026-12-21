using CrestCore.Contracts;

namespace CrestCore.Application;

/// The Space's pinned tabs as tiles, which slide with their Space and fold
/// into the row's More menu where the row runs out of room.
internal sealed class LayoutPinnedTabs(LayoutPiece piece) : LayoutComponent(piece) {
    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.FieldPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
