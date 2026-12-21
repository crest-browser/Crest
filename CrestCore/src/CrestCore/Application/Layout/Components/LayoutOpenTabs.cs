using CrestCore.Contracts;

namespace CrestCore.Application;

/// The Space's open tabs: a list down a side, a strip of chips across a bar,
/// which narrows and scrolls where its row runs out of room.
internal sealed class LayoutOpenTabs(LayoutPiece piece) : LayoutComponent(piece) {
    #region Variables

    public override LayoutSqueeze Squeeze => LayoutSqueeze.Scrolls;

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.FieldPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
