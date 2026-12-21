using CrestCore.Contracts;

namespace CrestCore.Application;

/// The widgets as one deck: a card down a side, a capsule as tall as a
/// row's fields across a bar. It leaves its row where the row runs out of
/// room.
internal sealed class LayoutWidgets(LayoutPiece piece) : LayoutComponent(piece) {
    #region Actions - Standing Down a Side

    /// As tall as the deck's card down a wide side.
    protected override double StandingHeight(bool inRail, int columns, LayoutColumnFacts facts) =>
        inRail ? base.StandingHeight(inRail, columns, facts) : facts.WidgetsHeight;

    #endregion

    #region Actions - Sizing Where It Draws

    /// Down a side in the editor, as tall as the deck's card.
    protected override double? FixedHeight(LayoutSizingFacts facts) =>
        !facts.IsHeld && !facts.SpansRows && facts.InEditor && facts.Form == LayoutForm.Column
            ? facts.WidgetsHeight : base.FixedHeight(facts);

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.FieldPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
