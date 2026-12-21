using CrestCore.Contracts;

namespace CrestCore.Application;

/// Places a window's layout for its size in one pass: each corner's owner
/// claims its rectangle, each edge takes its own from the window less the
/// corners it gives up, each edge hands its components their slots and
/// shares out what room is left by weight, and the page takes the rest. It
/// changes nothing, so a window runs it on every frame of a resize.
internal sealed class WindowLayoutPass {
    #region Types

    /// A side as the pass resolves it: its region, the width it stands at
    /// and whether it shows in the window and takes room from the page.
    private sealed record Side(LayoutRegion Region, double Width, bool IsRail, bool Shows, bool Docks);

    /// A bar as the pass resolves it: its region, its rows, whether they
    /// wrap onto a second row, and whether it hides until revealed.
    private sealed record Bar(LayoutRegion Region, IReadOnlyList<LayoutRow> Rows, bool Wraps, bool Hides, bool Revealed) {
        public int RowCount => Rows.Count == 1 && Wraps ? 2 : Rows.Count;

        public double Height => WindowLayoutPass.BarHeight(RowCount);

        public double Depth => Hides && !Revealed ? RevealStrip : Height;
    }

    #endregion

    #region Static Variables

    /// How tall a bar's first row stands, under the window's title bar.
    public const double TitleBarHeight = LayoutEdge.UnitDepth;

    /// The gap between a bar's rows of fields.
    public const double RowGap = LayoutPieceKind.SideInsetPoints - (LayoutPieceKind.FieldPoints - LayoutPieceKind.UnitPoints);

    /// How far a bar's fields stand in from its top.
    public const double BarRowInset = (TitleBarHeight - LayoutPieceKind.FieldPoints) / 2;

    /// The narrowest the page stands between the sides.
    public const double MinimumPageWidth = 320;

    /// How far into the window a hidden edge reaches, for the pointer to
    /// reveal it.
    public const double RevealStrip = 5;

    #endregion

    #region Variables

    private readonly DeviceLayout layout;
    private readonly WindowFacts facts;
    private readonly Side? primary;
    private readonly Side? secondary;
    private readonly Bar? top;
    private readonly Bar? bottom;

    #endregion

    #region Constructors

    public WindowLayoutPass(DeviceLayout layout, WindowFacts facts) {
        this.layout = layout;
        this.facts = facts;
        var sides = layout.Regions.Where(region => region.Edge.IsSide && region.Extent > 0).ToList();
        var primaryRegion = sides.FirstOrDefault(HoldsOpenTabs) ?? sides.FirstOrDefault();
        var secondaryRegion = sides.FirstOrDefault(region => region.Edge != primaryRegion?.Edge);
        primary = primaryRegion is null ? null : PrimarySide(primaryRegion);
        secondary = secondaryRegion is null ? null : SecondarySide(secondaryRegion);
        top = BarAlong(LayoutEdge.Top, facts.RevealsTop);
        bottom = BarAlong(LayoutEdge.Bottom, facts.RevealsBottom);
    }

    #endregion

    #region Actions - Placing

    /// Where everything in the window stands.
    public WindowPlacement Run() {
        var window = new LayoutFrame(0, 0, facts.Width, facts.Height);
        var corners = LayoutCorner.All.Select(Corner).ToList();
        var edges = new List<LayoutEdgePlacement>();
        var components = new List<LayoutPlacement>();
        var grid = BarGrid;
        foreach (var bar in new[] { top, bottom }.OfType<Bar>()) {
            var placed = PlaceBar(bar, corners, grid);
            edges.Add(placed);
            if (!bar.Hides || bar.Revealed) components.AddRange(PlaceRows(bar, placed));
        }
        foreach (var side in new[] { primary, secondary }.OfType<Side>()) edges.Add(PlaceSide(side, corners));
        foreach (var corner in corners.Where(corner => corner.Owner.HoldsPieces)) components.AddRange(PlaceCorner(corner, grid));
        return new(window, edges, corners, components, Page);
    }

    /// The page: what the sides that dock and the bars that stand leave of
    /// the window, within the window's even frame where nothing stands beside
    /// it.
    private LayoutFrame Page {
        get {
            var leading = Reserve(LayoutEdge.Leading);
            var trailing = Reserve(LayoutEdge.Trailing);
            var topDepth = top is { Hides: false } ? top.Height : facts.PageFrame;
            var bottomDepth = bottom is { Hides: false } ? bottom.Height : facts.PageFrame;
            return new LayoutFrame(0, 0, facts.Width, facts.Height).Inset(
                top: topDepth,
                leading: leading + (leading > 0 ? facts.PageBesideSide : facts.PageFrame),
                bottom: bottomDepth,
                trailing: trailing + (trailing > 0 ? facts.PageBesideSide : facts.PageFrame));
        }
    }

    /// How much of the window's width the side along `edge` takes from the
    /// page: its width where it shows and docks, else none.
    private double Reserve(LayoutEdge edge) {
        var side = SideAlong(edge);
        if (side is not { Shows: true, Docks: true }) return 0;
        if (side == primary) return side.Width;
        // The side across from the sidebar gives way so the page keeps its
        // narrowest width, though never narrower than a rail.
        var sidebar = primary is { Shows: true, Docks: true } ? primary.Width : 0;
        var floor = Math.Max(MinimumPageWidth, PageFloor);
        return Math.Min(side.Width, Math.Max(LayoutEdge.RailMinimumWidth, facts.Width - sidebar - floor));
    }

    private LayoutEdgePlacement PlaceBar(Bar bar, IReadOnlyList<LayoutCornerPlacement> corners, LayoutGrid grid) {
        var onTop = bar.Region.Edge == LayoutEdge.Top;
        var leading = Reaches(corners, bar.Region.Edge, LayoutEdge.Leading) ? 0 : Reserve(LayoutEdge.Leading);
        var trailing = Reaches(corners, bar.Region.Edge, LayoutEdge.Trailing) ? 0 : Reserve(LayoutEdge.Trailing);
        var depth = bar.Depth;
        var frame = new LayoutFrame(leading, onTop ? 0 : facts.Height - depth, Math.Max(0, facts.Width - leading - trailing), depth);
        return new(bar.Region.Edge, LayoutForm.Row, frame, grid, bar.RowCount, bar.Hides, depth);
    }

    private LayoutEdgePlacement PlaceSide(Side side, IReadOnlyList<LayoutCornerPlacement> corners) {
        var leading = side.Region.Edge == LayoutEdge.Leading;
        var below = top is { Hides: false } && Claims(corners, LayoutEdge.Top, side.Region.Edge) ? top.Height : 0;
        var above = bottom is { Hides: false } && Claims(corners, LayoutEdge.Bottom, side.Region.Edge) ? bottom.Height : 0;
        // A hidden side waits beside the window, out of it.
        var x = leading ? (side.Shows ? 0 : -side.Width) : (side.Shows ? facts.Width - side.Width : facts.Width);
        var frame = new LayoutFrame(x, below, side.Width, Math.Max(0, facts.Height - below - above));
        var form = side.IsRail ? LayoutForm.Rail : LayoutForm.Column;
        var grid = side.IsRail ? new LayoutGrid(1, side.Width, 0) : LayoutGrid.Across(side.Width, facts.ColumnGap);
        return new(side.Region.Edge, form, frame, grid, side.Region.Items.Count, !side.Shows, side.Shows ? side.Width : 0);
    }

    private IEnumerable<LayoutPlacement> PlaceRows(Bar bar, LayoutEdgePlacement placed) {
        var rows = bar.Rows.Count == 1 && bar.Wraps ? Wrapped(bar.Rows[0], placed) : bar.Rows;
        for (var index = 0; index < rows.Count; index++) {
            var y = placed.Frame.Y + BarRowInset + index * (LayoutPieceKind.FieldPoints + RowGap);
            var line = new LayoutFrame(placed.Frame.X, y, placed.Frame.Width, LayoutPieceKind.FieldPoints)
                .Inset(leading: LayoutGrid.Inset, trailing: LayoutGrid.Inset);
            foreach (var component in PlaceRow(rows[index], index, bar.Region.Edge, placed.Grid, placed.Frame, line))
                yield return component;
        }
    }

    private IEnumerable<LayoutPlacement> PlaceCorner(LayoutCornerPlacement corner, LayoutGrid grid) {
        var held = layout.Corner(corner.Corner);
        var line = corner.Frame.Top(TitleBarHeight).CenteredDown(LayoutPieceKind.FieldPoints)
            .Inset(leading: LayoutGrid.Inset, trailing: LayoutGrid.Inset);
        return PlaceRow(new LayoutRow(Guid.Empty, held.Items), 0, corner.Corner.Bar, grid, corner.Frame, line);
    }

    /// Places a row's components along `line`: empty room goes first where
    /// the row runs short, then components fold away in their kinds' order,
    /// those that narrow give way in proportion to what they may give, and
    /// those that grow share what is left by weight.
    private IEnumerable<LayoutPlacement> PlaceRow(LayoutRow row, int rowIndex, LayoutEdge edge, LayoutGrid grid,
        LayoutFrame parent, LayoutFrame line) {
        var components = row.Items.OfType<LayoutPiece>().Select(LayoutComponent.Of).ToList();
        var form = LayoutForm.Row;
        var least = components.Select(component => component.NarrowestWidth(grid)).ToList();
        var full = components.Select(component => component.FullWidth(grid)).ToList();
        var grows = components.Select(component => component.Grows(form) || component.Kind.Role.IsEmptyRoom).ToList();
        var shown = Enumerable.Range(0, components.Count).ToList();
        double LeastNeeded() => shown.Sum(index => least[index]) + Math.Max(0, shown.Count - 1) * grid.Gap;
        foreach (var index in shown.Where(index => components[index].Squeeze.VanishesFirst).Reverse().ToList()) {
            if (LeastNeeded() <= line.Width + 0.5) break;
            shown.Remove(index);
        }
        var folded = new HashSet<int>();
        foreach (var index in FoldOrder(components)) {
            if (LeastNeeded() <= line.Width + 0.5) break;
            shown.Remove(index);
            folded.Add(index);
        }
        var fixedWidth = shown.Where(index => !grows[index]).Sum(index => full[index]);
        var growers = shown.Where(index => grows[index]).ToList();
        var gaps = Math.Max(0, shown.Count - 1) * grid.Gap;
        var growersLeast = growers.Sum(index => least[index]);
        var spare = Math.Max(0, line.Width - fixedWidth - gaps - growersLeast);
        var weights = growers.Sum(index => components[index].Weight);
        var shortfall = Math.Max(0, fixedWidth + gaps + growersLeast - line.Width);
        var slack = shown.Sum(index => full[index] - least[index]);
        var giving = slack > 0 ? Math.Min(1, shortfall / slack) : 0;
        var x = line.X;
        for (var index = 0; index < components.Count; index++) {
            var component = components[index];
            if (!shown.Contains(index)) {
                var state = new LayoutPlacementState(IsFolded: folded.Contains(index), IsHidden: !folded.Contains(index),
                    DropsTitles: false);
                yield return new(component.Piece.Id, component.Kind, form, edge, line with { X = x, Width = 0 }, 0, state);
                continue;
            }
            var width = grows[index]
                ? least[index] + (weights > 0 ? spare * component.Weight / weights : 0)
                : full[index] - (full[index] - least[index]) * giving;
            var slot = new LayoutSlot(index, components.Count, rowIndex, edge, form, grid, parent,
                line with { X = x, Width = width }, facts.CornerRadius);
            yield return component.Place(slot);
            x += width + grid.Gap;
        }
    }

    /// The order a row folds its components in: their kinds' order, then
    /// those its More menu holds, from the row's end. What the window must
    /// keep in view never folds.
    private IEnumerable<int> FoldOrder(IReadOnlyList<LayoutComponent> components) =>
        Enumerable.Range(0, components.Count)
            .Where(index => components[index].Squeeze.Folds && !KeepsInView(components[index].Piece))
            .OrderBy(index => components[index].Kind.FoldPriority > 0
                ? components[index].Kind.FoldPriority
                : components[index].Squeeze.OffersMenuRow ? int.MaxValue - 1 : int.MaxValue)
            .ThenByDescending(index => index);

    #endregion

    #region Actions - Corners

    /// Who owns `corner` and the rectangle it claims: its side's, unless a
    /// bar along it is open and the layout gives it to the bar, while the bar
    /// shows, or to itself.
    private LayoutCornerPlacement Corner(LayoutCorner corner) {
        var side = SideAlong(corner.Side);
        var bar = BarAlong(corner.Bar);
        var held = layout.Corners.FirstOrDefault(held => held.Corner == corner);
        var owner = side is null || bar is null || held is null || (held.Owner == LayoutCornerOwner.Bar && bar.Hides)
            ? LayoutCornerOwner.Side
            : held.Owner;
        if (side is null || bar is null) return new(corner, owner, LayoutFrame.Zero);
        var x = corner.Side == LayoutEdge.Leading ? 0 : facts.Width - side.Width;
        var y = corner.Bar == LayoutEdge.Top ? 0 : facts.Height - bar.Height;
        return new(corner, owner, new LayoutFrame(x, y, side.Width, bar.Height));
    }

    /// Whether the bar along `bar` reaches over the side toward `end`.
    private static bool Reaches(IReadOnlyList<LayoutCornerPlacement> corners, LayoutEdge bar, LayoutEdge end) =>
        corners.Any(corner => corner.Corner.Bar == bar && corner.Corner.Side == end && corner.Owner.TakesFromSide);

    /// Whether the corner where `bar` meets `side` takes its room from the
    /// side.
    private static bool Claims(IReadOnlyList<LayoutCornerPlacement> corners, LayoutEdge bar, LayoutEdge side) =>
        Reaches(corners, bar, side);

    #endregion

    #region Actions - Sides

    private Side PrimarySide(LayoutRegion region) {
        var isRail = LayoutEdge.IsRailWidth(region.Extent);
        var width = isRail ? region.Extent : Math.Max(facts.SidebarWidth, LeastWideWidth(region));
        var shows = facts.SidebarShown && !facts.PageOnly;
        return new(region, width, isRail, shows, shows && facts.SidebarDocked);
    }

    private Side SecondarySide(LayoutRegion region) {
        var isRail = LayoutEdge.IsRailWidth(region.Extent);
        var width = isRail ? region.Extent : Math.Max(region.Extent, LeastWideWidth(region));
        var conceals = facts.PageOnly || (!facts.SidebarShown && region.HidesWithSidebar);
        var hides = conceals || region.AutoHides;
        var shows = !hides || facts.RevealsSecondary;
        return new(region, width, isRail, shows, !hides);
    }

    private Side? SideAlong(LayoutEdge edge) => new[] { primary, secondary }.OfType<Side>().FirstOrDefault(side => side.Region.Edge == edge);

    /// The narrowest a wide side stands: wide enough for the columns its
    /// widest row, and any corner of its own beside it, needs.
    private double LeastWideWidth(LayoutRegion region) {
        var rows = region.Items.OfType<LayoutRow>()
            .Concat(layout.Corners.Where(corner => corner.Owner.HoldsPieces && corner.Corner.Side == region.Edge)
                .Select(corner => new LayoutRow(Guid.Empty, corner.Items)));
        var columns = rows.Select(LeastColumns).DefaultIfEmpty(0).Max();
        return Math.Max(2 * LayoutGrid.Inset, LayoutGrid.Floor(columns, facts.ColumnGap));
    }

    private static bool HoldsOpenTabs(LayoutRegion region) =>
        region.Items.SelectMany(item => item.Pieces()).Any(piece => piece.Kind == LayoutPieceKind.OpenTabs);

    #endregion

    #region Actions - Bars

    private Bar? BarAlong(LayoutEdge edge, bool revealed) {
        var region = layout.Region(edge);
        var rows = region.Items.OfType<LayoutRow>().ToList();
        if (rows.Count == 0) return null;
        var ownsCorner = layout.Corners.Any(corner => corner.Corner.Bar == edge && corner.Owner.HoldsPieces);
        var conceals = facts.PageOnly || (!facts.SidebarShown && region.HidesWithSidebar);
        var holdsButtons = edge == LayoutEdge.Top && rows[0].Items.FirstOrDefault() is LayoutPiece { Kind: var kind }
            && kind == LayoutPieceKind.WindowButtons;
        var hides = !ownsCorner && (conceals || (region.AutoHides && !holdsButtons));
        var bar = new Bar(region, rows, Wraps: false, hides, revealed);
        return bar with { Wraps = rows.Count == 1 && LeastColumns(rows[0]) > ColumnsAcross(bar) };
    }

    private Bar? BarAlong(LayoutEdge edge) => edge == LayoutEdge.Top ? top : edge == LayoutEdge.Bottom ? bottom : null;

    /// How many of the bar's columns fit across the room it stands in.
    private int ColumnsAcross(Bar bar) {
        var grid = BarGrid;
        var leading = primary is { Shows: true, Docks: true, Region.Edge: var edge } && edge == LayoutEdge.Leading ? primary.Width : 0;
        var trailing = primary is { Shows: true, Docks: true, Region.Edge: var other } && other == LayoutEdge.Trailing ? primary.Width : 0;
        var room = facts.Width - leading - trailing - 2 * LayoutGrid.Inset;
        return Math.Max(1, (int)Math.Floor((room + grid.Gap) / Math.Max(1, grid.Pitch)));
    }

    /// The columns the bars stand on: the sidebar's, carried across the page
    /// where it is wide, else the standard side's.
    private LayoutGrid BarGrid =>
        primary is { IsRail: false } side ? LayoutGrid.Across(side.Width, facts.ColumnGap) : LayoutGrid.Standard(facts.ColumnGap);

    /// How tall a bar of `rows` rows stands.
    public static double BarHeight(int rows) =>
        rows <= 0 ? 0 : TitleBarHeight + (rows - 1) * (LayoutPieceKind.FieldPoints + RowGap);

    /// The rows `row` wraps onto when its least columns outgrow the bar:
    /// what fits in order on the first, the rest on the second.
    private IReadOnlyList<LayoutRow> Wrapped(LayoutRow row, LayoutEdgePlacement placed) {
        var columns = Math.Max(1, (int)Math.Floor((placed.Frame.Width - 2 * LayoutGrid.Inset + placed.Grid.Gap) / Math.Max(1, placed.Grid.Pitch)));
        var first = new List<LayoutItem>();
        var rest = new List<LayoutItem>();
        var used = 0;
        foreach (var item in row.Items) {
            var needs = item.Pieces().Sum(piece => LayoutComponent.Of(piece).LeastColumns(facts.ColumnGap));
            if (rest.Count == 0 && (first.Count == 0 || used + needs <= columns)) {
                first.Add(item);
                used += needs;
            } else {
                rest.Add(item);
            }
        }
        return rest.Count == 0 ? [row] : [row with { Items = first }, new LayoutRow(Guid.Empty, rest)];
    }

    /// The narrowest the page may stand: wide enough for the widest bar
    /// row's least columns.
    private double PageFloor {
        get {
            var rows = new[] { top, bottom }.OfType<Bar>().SelectMany(bar => bar.Rows);
            var columns = rows.Select(LeastColumns).DefaultIfEmpty(0).Max();
            return Math.Max(MinimumPageWidth, LayoutGrid.Standard(facts.ColumnGap).Span(columns) + 2 * LayoutGrid.Inset);
        }
    }

    #endregion

    #region Actions - Rows

    /// The fewest columns `row` takes: those of what it keeps in view, and a
    /// column for its More menu where anything folds into it.
    private int LeastColumns(LayoutRow row) {
        var components = row.Pieces().Select(LayoutComponent.Of).ToList();
        var kept = components.Where(component => KeepsInView(component.Piece));
        var foldsIntoMenu = components.Any(component => !KeepsInView(component.Piece) && component.Squeeze.OffersMenuRow);
        return kept.Sum(component => component.LeastColumns(facts.ColumnGap)) + (foldsIntoMenu ? 1 : 0);
    }

    /// Whether the window keeps `piece` in view however little room its row
    /// has: what every layout must keep, the site's controls, and the
    /// address field where no site controls stand on their own.
    private bool KeepsInView(LayoutPiece piece) =>
        piece.Kind.IsRequired || piece.Kind == LayoutPieceKind.SiteControls
            || (piece.Kind == LayoutPieceKind.AddressField && !ShowsSiteControlsAlone);

    private bool ShowsSiteControlsAlone =>
        layout.Regions.SelectMany(region => region.Items).Concat(layout.Corners.SelectMany(corner => corner.Items))
            .SelectMany(item => item.Pieces()).Any(piece => piece.Kind == LayoutPieceKind.SiteControls);

    #endregion
}
