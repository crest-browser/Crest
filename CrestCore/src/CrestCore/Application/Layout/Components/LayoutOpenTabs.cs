using CrestCore.Contracts;

namespace CrestCore.Application;

/// The Space's open tabs: a list down a side, a strip of chips across a bar,
/// which narrows and scrolls where its row runs out of room.
internal sealed class LayoutOpenTabs(LayoutPiece piece) : LayoutComponent(piece) {
    #region Variables

    public override LayoutSqueeze Squeeze => LayoutSqueeze.Scrolls;

    #endregion

    #region Actions - Standing Down a Side

    /// Down a wide side, as few rows as it may take while it grows.
    protected override double StandingHeight(bool inRail, int columns, LayoutColumnFacts facts) =>
        inRail ? base.StandingHeight(inRail, columns, facts) : LayoutPieceKind.Span(Math.Max(1, Kind.Side?.Minimum ?? 1));

    /// Its tab rows, the Space's title the first, at the person's tab size
    /// and spacing.
    protected override double? RowPitch(double tabRowPitch) => tabRowPitch;

    #endregion

    #region Actions - Resizing

    /// Down a wide side, it steps a tab row at a time, nothing between them.
    protected override LayoutSteps ColumnSteps(LayoutResizeFacts facts) => new(facts.TabRowPitch, 0, 0);

    protected override bool FollowsGrabberDown => true;

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.FieldPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
