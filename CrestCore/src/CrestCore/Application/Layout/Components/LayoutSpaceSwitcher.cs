using CrestCore.Contracts;

namespace CrestCore.Application;

/// Every Space in a well, to switch to in one click, as tall as a row's
/// fields. Down a wide side its Spaces wrap into as many rows as it takes,
/// the rows sharing the well's padding between them.
internal sealed class LayoutSpaceSwitcher(LayoutPiece piece) : LayoutComponent(piece) {
    #region Static Variables

    /// The room inside the well round its Spaces, which its rows share.
    private const double WellPadding = 3;

    #endregion

    #region Variables

    /// How tall its well stands with its rows: a field's height for the
    /// first, and a field's less the padding for each after it.
    private double WellHeight => Math.Max(1, Piece.Units) * (LayoutPieceKind.FieldPoints - WellPadding) + WellPadding;

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.FieldPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion

    #region Actions - Standing Down a Side

    /// Down a wide side, as tall as its well.
    protected override double StandingHeight(bool inRail, int columns, LayoutColumnFacts facts) =>
        inRail ? base.StandingHeight(inRail, columns, facts) : WellHeight;

    /// Down a wide side, as tall as its well, wherever its side stands it.
    protected override double? FixedHeight(LayoutSizingFacts facts) =>
        facts.Form == LayoutForm.Column && !facts.IsHeld && !facts.SpansRows ? WellHeight : base.FixedHeight(facts);

    protected override double UnitsHeight(LayoutSizingFacts facts) =>
        facts.Form == LayoutForm.Column ? WellHeight : base.UnitsHeight(facts);

    #endregion

    #region Actions - Resizing

    /// Down a wide side, its rows, from its side's fewest to its most.
    protected override LayoutSpan? FormSpan(LayoutResizeFacts facts) =>
        facts.Form == LayoutForm.Column ? Kind.Side : base.FormSpan(facts);

    /// Down a wide side its grabber snaps to its well's rows.
    protected override LayoutSteps? ColumnSteps(LayoutResizeFacts facts) =>
        new(LayoutPieceKind.FieldPoints - WellPadding, 0, WellPadding);

    #endregion
}
