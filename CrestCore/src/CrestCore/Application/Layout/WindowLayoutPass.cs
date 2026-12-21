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

    /// A bar as the pass resolves it: its region, its own rows, the rows it
    /// stands its pieces in, its one row in two where the window is too
    /// narrow for it, what it holds in the window's corner for the sidebar,
    /// and whether it hides until revealed.
    private sealed record Bar(LayoutRegion Region, IReadOnlyList<LayoutRow> Rows, IReadOnlyList<LayoutRow> Lines,
        IReadOnlyList<LayoutPiece> Lead, bool Hides, bool Revealed) {
        public int RowCount => Lines.Count;

        public double Height => WindowLayoutPass.BarHeight(RowCount);

        public double Depth => Hides && !Revealed ? RevealStrip : Height;
    }

    /// The sidebar's side and the top bar once the bar takes the pieces the
    /// side leads with that keep the window's corner: held in the corner at
    /// the bar's start, or lent to its row while the sidebar hides. `Lends`
    /// holds those pieces whether or not the bar has them now.
    private sealed record Lending(LayoutRegion? Side, LayoutRegion Top, IReadOnlyList<LayoutPiece> Lead,
        IReadOnlyList<LayoutPiece> Lends);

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
    private readonly LayoutMeasuring measuring;
    private readonly Side? primary;
    private readonly IReadOnlyList<LayoutPiece> primaryLends;
    private readonly Side? secondary;
    private readonly Bar? top;
    private readonly Bar? bottom;

    #endregion

    #region Constructors

    public WindowLayoutPass(DeviceLayout layout, WindowFacts facts) {
        this.layout = layout;
        this.facts = facts;
        measuring = new LayoutMeasuring(layout, facts.ColumnGap);
        var sides = layout.Regions.Where(region => region.Edge.IsSide && region.Extent > 0).ToList();
        var primaryRegion = sides.FirstOrDefault(HoldsOpenTabs) ?? sides.FirstOrDefault();
        var secondaryRegion = sides.FirstOrDefault(region => region.Edge != primaryRegion?.Edge);
        var lending = Lend(primaryRegion, layout.Region(LayoutEdge.Top));
        primary = lending.Side is null ? null : PrimarySide(lending.Side);
        primaryLends = lending.Lends;
        secondary = secondaryRegion is null ? null : SecondarySide(secondaryRegion);
        top = BarAlong(lending.Top, facts.RevealsTop, lending.Lead);
        bottom = BarAlong(layout.Region(LayoutEdge.Bottom), facts.RevealsBottom, []);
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
        var route = SiteRoute(corners);
        return new(window, edges, corners, components, Page, route?.Id, route?.Component.AskingSiteControls, LibraryEdge,
            LibrarySearch, NewFilesCarrier);
    }

    /// The button new files pile on: Downloads wherever the layout places
    /// it, standing or held in an address field, which takes them from the
    /// Library; else the Library's.
    private Guid? NewFilesCarrier {
        get {
            var pieces = layout.Pieces().ToList();
            return pieces.FirstOrDefault(piece => piece.Kind == LayoutPieceKind.Downloads)?.Id
                ?? pieces.SelectMany(piece => piece.Holds ?? []).FirstOrDefault(held => held.Kind == LayoutPieceKind.Downloads)?.Id
                ?? pieces.FirstOrDefault(piece => piece.Kind == LayoutPieceKind.Library)?.Id;
        }
    }

    /// The address field in the side whose pages slide with the Space,
    /// where the Library opens: a wide side holding a piece of the Space's
    /// own.
    private Guid? LibrarySearch {
        get {
            if (primary is not { IsRail: false } side || !side.Region.Items.Any(item => item is LayoutPiece { Kind.IsPerSpace: true })) return null;
            return side.Region.Items.SelectMany(item => item.Pieces()).FirstOrDefault(piece => piece.Kind.HoldsButtons)?.Id;
        }
    }

    /// The component a page's prompts ask from: a Site Controls piece of its
    /// own where it shows, down a side, in a bar that shows or in a corner
    /// of its own; else the address field where it stands as a field, which
    /// carries the Site Controls, in a bar, a wide side or a corner of its
    /// own; else a Site Controls piece wherever it stands.
    private LayoutPiece? SiteRoute(IReadOnlyList<LayoutCornerPlacement> corners) {
        var sides = new[] { primary, secondary }.OfType<Side>().ToList();
        var bars = new[] { top, bottom }.OfType<Bar>().ToList();
        var owned = corners.Where(corner => corner.Owner.HoldsPieces).SelectMany(corner => layout.Corner(corner.Corner).Items).ToList();
        static IEnumerable<LayoutPiece> Pieces(IEnumerable<LayoutItem> items) => items.SelectMany(item => item.Pieces());
        static bool IsSiteControls(LayoutPiece piece) => piece.Kind == LayoutPieceKind.SiteControls;
        var shown = Pieces([.. sides.SelectMany(side => side.Region.Items), .. bars.Where(bar => !bar.Hides).SelectMany(bar => bar.Region.Items), .. owned]);
        var fields = Pieces([.. sides.Where(side => !side.IsRail).SelectMany(side => side.Region.Items), .. bars.SelectMany(bar => bar.Region.Items), .. owned]);
        return shown.FirstOrDefault(IsSiteControls) ?? fields.FirstOrDefault(piece => piece.Kind.HoldsButtons)
            ?? layout.Pieces().FirstOrDefault(IsSiteControls);
    }

    /// The window's side the Library's own sidebar slides in from: that of
    /// the side holding a button that opens it, or of the end of the bar the
    /// button stands toward. A button before a bar row's first piece that
    /// grows stands toward its start, one after it toward its end, and in a
    /// row with none, toward the nearer end. Without one, the sidebar's.
    private LayoutEdge LibraryEdge {
        get {
            static bool Opens(LayoutPiece piece) =>
                piece.Kind.Command?.OpensLibrary == true || (piece.Holds ?? []).Any(held => held.Kind.Command?.OpensLibrary == true);
            foreach (var side in new[] { primary, secondary }.OfType<Side>())
                if (side.Region.Items.SelectMany(item => item.Pieces()).Any(Opens)) return side.Region.Edge;
            foreach (var bar in new[] { top, bottom }.OfType<Bar>()) {
                foreach (var row in bar.Rows) {
                    var pieces = row.Pieces().ToList();
                    var index = pieces.FindIndex(Opens);
                    if (index < 0) continue;
                    var growing = pieces.FindIndex(piece => piece.Grows);
                    var leading = growing >= 0 && growing != index ? index < growing : index * 2 < pieces.Count;
                    return leading ? LayoutEdge.Leading : LayoutEdge.Trailing;
                }
            }
            return primary?.Region.Edge ?? LayoutEdge.Leading;
        }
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
        return new(bar.Region.Edge, LayoutForm.Row, frame, grid, bar.Lines, bar.Lead, [], bar.Hides, depth);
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
        var rows = side.Region.Items.OfType<LayoutRow>().ToList();
        var lends = side == primary ? primaryLends : [];
        return new(side.Region.Edge, form, frame, grid, rows, [], lends, !side.Shows, side.Shows ? side.Width : 0);
    }

    private IEnumerable<LayoutPlacement> PlaceRows(Bar bar, LayoutEdgePlacement placed) {
        var band = RowBand(bar.Region.Edge, bar.Hides, bar.Lead);
        var top = placed.Frame.Y + BarRowInset;
        if (bar.Lead.Count > 0) {
            var lead = new LayoutFrame(LayoutGrid.Inset, top, LeadWidth(bar.Lead) - LayoutGrid.Inset - placed.Grid.Gap,
                LayoutPieceKind.FieldPoints);
            foreach (var component in PlaceRow(new LayoutRow(Guid.Empty, [.. bar.Lead]), 0, bar.Region.Edge, placed.Grid,
                         placed.Frame, lead))
                yield return component;
        }
        for (var index = 0; index < bar.Lines.Count; index++) {
            var y = top + index * (LayoutPieceKind.FieldPoints + RowGap);
            var line = new LayoutFrame(band.X, y, band.Width, LayoutPieceKind.FieldPoints)
                .Inset(leading: LayoutGrid.Inset, trailing: LayoutGrid.Inset);
            foreach (var component in PlaceRow(bar.Lines[index], index, bar.Region.Edge, placed.Grid, placed.Frame, line))
                yield return component;
        }
    }

    private IEnumerable<LayoutPlacement> PlaceCorner(LayoutCornerPlacement corner, LayoutGrid grid) {
        var held = layout.Corner(corner.Corner);
        var line = corner.Frame.Top(TitleBarHeight).CenteredDown(LayoutPieceKind.FieldPoints)
            .Inset(leading: LayoutGrid.Inset, trailing: LayoutGrid.Inset);
        return PlaceRow(new LayoutRow(Guid.Empty, held.Items), 0, corner.Corner.Bar, grid, corner.Frame, line);
    }

    /// Places a row's components along `line`, as `LayoutRowFit` fits them
    /// at the widths their sizing gives.
    private IEnumerable<LayoutPlacement> PlaceRow(LayoutRow row, int rowIndex, LayoutEdge edge, LayoutGrid grid,
        LayoutFrame parent, LayoutFrame line) {
        var form = LayoutForm.Row;
        var entries = row.Items.OfType<LayoutPiece>().Select(LayoutComponent.Of)
            .Select(component => new LayoutRowFit.Entry(component, component.NarrowestWidth(grid), component.FullWidth(grid),
                component.Grows(form) || component.Kind.Role.IsEmptyRoom))
            .ToList();
        var fit = new LayoutRowFit(entries, grid.Gap, folds: true, more: grid.Span(1), layout.KeepsInView).Fit(line.Width);
        for (var index = 0; index < entries.Count; index++) {
            var component = entries[index].Component;
            var spot = fit.Spots[index];
            var given = line with { X = line.X + spot.X, Width = spot.Width };
            yield return spot.State == LayoutPlacementState.Shown
                ? component.Place(new LayoutSlot(index, entries.Count, rowIndex, edge, form, grid, parent, given, facts.CornerRadius))
                : new LayoutPlacement(component.Piece.Id, component.Kind, form, edge, given, 0, spot.State);
        }
    }

    #endregion

    #region Actions - Corners

    /// Who owns `corner` and the rectangle it claims: its side's, unless a
    /// bar along it is open and the layout gives it to the bar, while the bar
    /// shows, or to itself.
    private LayoutCornerPlacement Corner(LayoutCorner corner) {
        var side = SideAlong(corner.Side);
        var bar = BarAlong(corner.Bar);
        if (side is null || bar is null) return new(corner, LayoutCornerOwner.Side, LayoutFrame.Zero);
        var owner = OwnerOf(corner.Side, corner.Bar, bar.Hides);
        var x = corner.Side == LayoutEdge.Leading ? 0 : facts.Width - side.Width;
        var y = corner.Bar == LayoutEdge.Top ? 0 : facts.Height - bar.Height;
        return new(corner, owner, new LayoutFrame(x, y, side.Width, bar.Height));
    }

    /// Who owns the corner where `side` meets `bar`: the layout's owner,
    /// except that a bar that hides gives its corner back to the side.
    private LayoutCornerOwner OwnerOf(LayoutEdge side, LayoutEdge bar, bool barHides) {
        var held = layout.Corners.FirstOrDefault(held => held.Corner.Side == side && held.Corner.Bar == bar);
        return held is null || (held.Owner == LayoutCornerOwner.Bar && barHides) ? LayoutCornerOwner.Side : held.Owner;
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

    private double LeastWideWidth(LayoutRegion region) => measuring.LeastWideWidth(region);

    private static bool HoldsOpenTabs(LayoutRegion region) =>
        region.Items.SelectMany(item => item.Pieces()).Any(piece => piece.Kind == LayoutPieceKind.OpenTabs);

    #endregion

    #region Actions - Bars

    private Bar? BarAlong(LayoutRegion region, bool revealed, IReadOnlyList<LayoutPiece> lead) {
        var rows = region.Items.OfType<LayoutRow>().ToList();
        if (rows.Count == 0) return null;
        var hides = BarHides(region);
        var lines = rows.Count == 1 ? Wrapped(rows[0], ColumnsAcross(RowBand(region.Edge, hides, lead))) : rows;
        return new Bar(region, rows, lines, lead, hides, revealed);
    }

    private Bar? BarAlong(LayoutEdge edge) => edge == LayoutEdge.Top ? top : edge == LayoutEdge.Bottom ? bottom : null;

    /// Whether the bar along `region` hides until the pointer reveals it: as
    /// its region says, or for now with the sidebar or for the page only.
    /// One beside a corner of its own stays, as the corner would otherwise
    /// stand alone, and a top bar that starts with the window's buttons
    /// stays as they are the window's own, though it goes for now with the
    /// sidebar or for the page only.
    private bool BarHides(LayoutRegion region) {
        var ownsCorner = layout.Corners.Any(corner => corner.Corner.Bar == region.Edge && corner.Owner.HoldsPieces);
        var conceals = facts.PageOnly || (!facts.SidebarShown && region.HidesWithSidebar);
        var holdsButtons = region.Edge == LayoutEdge.Top && StartsWithWindowButtons(region.Items.OfType<LayoutRow>().FirstOrDefault());
        return !ownsCorner && (conceals || (region.AutoHides && !holdsButtons));
    }

    /// The sidebar's side and the top bar once the bar takes the pieces the
    /// side leads with that keep the window's corner, while the bar stays on
    /// show: a sidebar along the window's leading edge leaves them in the
    /// corner at the start of a bar that starts with no window buttons of
    /// its own, whether or not the sidebar shows, and any other sidebar
    /// lends them to the bar's row, after its own window buttons, while it
    /// hides.
    private Lending Lend(LayoutRegion? side, LayoutRegion topRegion) {
        var none = new Lending(side, topRegion, [], []);
        var row = topRegion.Items.OfType<LayoutRow>().FirstOrDefault();
        if (side is null || facts.PageOnly || row is null || BarHides(topRegion)
            || side.Items.FirstOrDefault() is not LayoutRow head)
            return none;
        var lent = head.Items.TakeWhile(item => item is LayoutPiece { Kind.KeepsWindowCorner: true }).ToList();
        if (lent.Count == 0) return none;
        var dropped = side with { Items = [head with { Items = [.. head.Items.Skip(lent.Count)] }, .. side.Items.Skip(1)] };
        IReadOnlyList<LayoutPiece> lends = [.. lent.OfType<LayoutPiece>()];
        if (side.Edge == LayoutEdge.Leading && !StartsWithWindowButtons(row)) return new(dropped, topRegion, lends, lends);
        if (facts.SidebarShown) return none with { Lends = lends };
        var own = row.Items.TakeWhile(IsWindowButtons).Count();
        var lentRow = row with { Items = [.. row.Items.Take(own), .. lent, .. row.Items.Skip(own)] };
        var index = topRegion.Items.ToList().IndexOf(row);
        return new(dropped, topRegion with { Items = [.. topRegion.Items.Select((item, at) => at == index ? lentRow : item)] }, [],
            lends);
    }

    private static bool StartsWithWindowButtons(LayoutRow? row) => row?.Items.FirstOrDefault() is { } item && IsWindowButtons(item);

    private static bool IsWindowButtons(LayoutItem item) => item is LayoutPiece piece && piece.Kind == LayoutPieceKind.WindowButtons;

    /// Where across the window a bar's rows stand: past the side where the
    /// bar stops beside it, past a corner that holds pieces of its own, and
    /// past what the bar holds in the window's corner.
    private LayoutFrame RowBand(LayoutEdge edge, bool hides, IReadOnlyList<LayoutPiece> lead) {
        var leading = BarEnd(edge, LayoutEdge.Leading, hides);
        if (lead.Count > 0) leading = Math.Max(leading, LeadWidth(lead) - LayoutGrid.Inset);
        var trailing = BarEnd(edge, LayoutEdge.Trailing, hides);
        return new LayoutFrame(leading, 0, Math.Max(0, facts.Width - leading - trailing), 0);
    }

    /// How much of the window's width a bar gives up toward `end`: a corner
    /// of its own that stands there, none where it reaches over the side,
    /// else what the side takes from the page.
    private double BarEnd(LayoutEdge bar, LayoutEdge end, bool hides) {
        var side = SideAlong(end);
        if (side is null) return 0;
        var owner = OwnerOf(end, bar, hides);
        return owner.HoldsPieces ? side.Width : owner.TakesFromSide ? 0 : Reserve(end);
    }

    /// How wide the pieces a top bar holds in the window's corner stand,
    /// with the room before them and a gap after each.
    private double LeadWidth(IReadOnlyList<LayoutPiece> lead) =>
        LayoutGrid.Inset + lead.Sum(piece => LayoutComponent.Of(piece).FullWidth(BarGrid) + BarGrid.Gap);

    /// How many of the bars' columns fit across `band`.
    private int ColumnsAcross(LayoutFrame band) {
        var grid = BarGrid;
        var room = band.Width - 2 * LayoutGrid.Inset;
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
    private IReadOnlyList<LayoutRow> Wrapped(LayoutRow row, int columns) {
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
        return rest.Count == 0 ? [row] : [row with { Items = first }, new LayoutRow(LayoutFixedIds.WrappedRow, rest)];
    }

    private double PageFloor => measuring.PageFloor;

    #endregion
}
