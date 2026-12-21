using CrestCore.Contracts;

namespace CrestCore.Application;

/// Every Space in a well, to switch to in one click, as tall as a row's
/// fields.
internal sealed class LayoutSpaceSwitcher(LayoutPiece piece) : LayoutComponent(piece) {
    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.FieldPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
