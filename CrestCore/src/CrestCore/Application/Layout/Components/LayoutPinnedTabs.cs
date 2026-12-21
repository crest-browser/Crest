using CrestCore.Contracts;

namespace CrestCore.Application;

/// The Space's pinned tabs as tiles, which slide with their Space and fold
/// into the row's More menu where the row runs out of room. Down a wide side
/// it may grow, taking a share of what the side leaves and holding every pin,
/// but it starts at its size.
internal sealed class LayoutPinnedTabs(LayoutPiece piece) : LayoutComponent(piece) {
    #region Actions - Growing

    /// It starts at its size, as the sidebar's pins always stood.
    public override bool StartsGrowing(LayoutSpan span) => false;

    #endregion

    #region Actions - Sizing

    /// The pins it holds, kept as its side turns from a wide side to a
    /// rail or back: each row of their grid across a wide side is a row's
    /// tiles down a rail, and back. A rail never grows, so it stops.
    public override LayoutPiece Refitted(double oldWidth, double newWidth, LayoutEditFacts facts) {
        var (wasRail, isRail) = (LayoutEdge.IsRailWidth(oldWidth), LayoutEdge.IsRailWidth(newWidth));
        if (oldWidth <= 0 || newWidth <= 0 || wasRail == isRail || (isRail ? Kind.Rail : Kind.Side) is not { } span) return Piece;
        var perRow = facts.PinRows.PerRow(isRail ? oldWidth : newWidth);
        var held = isRail ? Piece.Units * perRow : (Piece.Units + perRow - 1) / perRow;
        return Piece with { Units = Math.Clamp(held, span.Minimum, span.Maximum), Grows = Piece.Grows && !isRail };
    }

    #endregion

    #region Actions - Standing Down a Side

    /// Down a wide side, as tall as the shown Space's grid on the plate that
    /// holds it in from its edge; down a rail, a cell for each pin it holds
    /// or the Space has, as many as a rail shows.
    protected override double StandingHeight(bool inRail, int columns, LayoutColumnFacts facts) =>
        inRail
            ? RailSpan(Math.Max(Math.Max(1, Piece.Units), facts.PinCount))
            : facts.PinnedHeight + 2 * facts.TileInset;

    /// How far `cells` cells reach down a rail, which shows no more than a
    /// Space may pin.
    private static double RailSpan(int cells) => LayoutPieceKind.Span(Math.Min(cells, TabPlacement.PinnedCapacity));

    /// Down a wide side, as tall as its grid however short its side.
    public override double LeastColumnHeight(double height, bool inRail, double tabRowPitch) =>
        inRail ? base.LeastColumnHeight(height, inRail, tabRowPitch) : height;

    /// Its grid stands as tall as its pins whatever its rows, which only say
    /// how many it holds.
    protected override double? RowsHeight(double tabRowPitch) => null;

    #endregion

    #region Actions - Measuring Across

    /// A cell for each pinned tab.
    protected override int CellsAcross(int pinCount, int extensionPins) => pinCount;

    #endregion

    #region Actions - Reaching Along Its Line

    /// How far `cells` tiles reach along its line: nowhere for none; down a
    /// rail, a cell each, as many as a rail shows; across a bar or a row, a
    /// cell each, and where it stands in `lines` of a bar's rows, as many
    /// columns as its tiles or the cells it holds fill across them, no more
    /// than it has tiles.
    public override double Reach(LayoutForm form, LayoutGridFacts grid, int lines, int cells) {
        if (cells <= 0) return 0;
        if (!form.IsAcross) return RailSpan(cells);
        var rows = Math.Max(1, lines);
        var columns = rows > 1 ? Math.Min(cells, (Math.Max(cells, Piece.Units * rows) + rows - 1) / rows) : cells;
        return grid.Span(columns);
    }

    #endregion

    #region Actions - Sizing Where It Draws

    /// Across a row, as far as the shown Space's pins reach, a cell each.
    protected override double AcrossWidth(LayoutSizingFacts facts) => facts.PinReach ?? base.AcrossWidth(facts);

    /// Across a row its pins stand as long as their cells, whatever their
    /// least.
    protected override double? UnitsWidth(LayoutSizingFacts facts, double? fixedWidth) =>
        facts.Form.IsAcross && facts.PinReach is not null ? fixedWidth : base.UnitsWidth(facts, fixedWidth);

    /// Across a row they squeeze as far as their least, and scroll, where
    /// their row runs short.
    protected override double? LeastWidthWhere(LayoutSizingFacts facts, double? fixedWidth, double? unitsWidth, bool growsAcross) =>
        facts.Form.IsAcross && facts.PinReach is not null && fixedWidth is { } width
            ? Math.Min(Kind.MinimumWidth, width) : base.LeastWidthWhere(facts, fixedWidth, unitsWidth, growsAcross);

    /// Down a rail, as far as the shown Space's pins reach, a cell at least.
    protected override double UnitsHeight(LayoutSizingFacts facts) =>
        facts.Form.IsRail && facts.PinReach is { } reach ? Math.Max(LayoutPieceKind.UnitPoints, reach) : base.UnitsHeight(facts);

    #endregion

    #region Actions - Resizing

    /// No size holds fewer than the most pins a Space has here: in cells
    /// along each of its lines, or down a wide side in rows of its grid.
    protected override LayoutSpan HoldingPins(LayoutSpan span, LayoutResizeFacts facts) {
        if (facts.MostPins <= 0) return span;
        var perLine = facts.Form == LayoutForm.Column ? PerRow(facts) : Math.Max(1, facts.Lines);
        var minimum = Math.Min(Math.Max(span.Minimum, (facts.MostPins + perLine - 1) / perLine), span.Maximum);
        return span with { Minimum = minimum, Standard = Math.Max(span.Standard, minimum) };
    }

    /// Down a wide side, it steps a row of its grid at a time, its plate
    /// holding the grid in from its ends.
    protected override LayoutSteps ColumnSteps(LayoutResizeFacts facts) =>
        new(facts.PinnedPitch, facts.PinnedGap, 2 * facts.PinRows.TileInset);

    protected override bool FollowsGrabberDown => true;

    /// A cell each along each of its lines, or down a wide side as many rows
    /// of its grid as it takes, up to the most a Space pins: every pin there
    /// while it grows.
    protected override int? PinsHeld(LayoutResizeFacts facts) =>
        facts.Form == LayoutForm.Column && Piece.Grows ? TabPlacement.PinnedCapacity
            : Math.Min(Piece.Units * (facts.Form == LayoutForm.Column ? PerRow(facts) : facts.Lines), TabPlacement.PinnedCapacity);

    /// How many pins a row of its grid holds in a plate as wide as it
    /// stands down a wide side.
    private static int PerRow(LayoutResizeFacts facts) => facts.PinRows.PerRow(facts.Width + 2 * LayoutPieceKind.SideInsetPoints);

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.FieldPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
