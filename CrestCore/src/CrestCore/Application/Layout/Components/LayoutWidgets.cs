using CrestCore.Contracts;

namespace CrestCore.Application;

/// The widgets as one deck: a card down a side, a capsule as tall as a
/// row's fields across a bar. It leaves its row where the row runs out of
/// room.
internal sealed class LayoutWidgets(LayoutPiece piece) : LayoutComponent(piece) {
    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.FieldPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
