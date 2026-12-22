using CrestCore.Contracts;

namespace CrestCore.Application;

/// Stands a window's layout at its size: which rows each bar and the sidebar
/// draw, what the top bar holds or takes for a sidebar that hides, what
/// hides until the pointer reaches it, and which piece answers for the
/// window's page, Library and downloads. It changes nothing, so a window
/// asks as it is resized.
internal sealed class WindowLayoutPass {
    #region Types

    /// A side as the pass resolves it: its region, the width it stands at,
    /// and how much of it the page gives up, and whether it hides.
    private sealed record Side(LayoutRegion Region, double Width, bool IsRail, bool Docks, bool Hides, bool IsConcealed);

    /// A bar as the pass resolves it: its region, its own rows, the rows it
    /// stands its pieces in, its one row in two where the window is too
    /// narrow for it, what it holds in the window's corner for the sidebar,
    /// and whether it hides.
    private sealed record Bar(LayoutRegion Region, IReadOnlyList<LayoutRow> Rows, IReadOnlyList<LayoutRow> Lines,
        IReadOnlyList<LayoutPiece> Lead, bool Hides, bool IsConcealed);

    /// The sidebar's side and the top bar once the bar takes the pieces the
    /// side leads with that keep the window's corner: held in the corner at
    /// the bar's start, or lent to its row while the sidebar hides. `Lends`
    /// holds those pieces whether or not the bar has them now.
    private sealed record Lending(LayoutRegion? Side, LayoutRegion Top, IReadOnlyList<LayoutPiece> Lead,
        IReadOnlyList<LayoutPiece> Lends);

    #endregion

    #region Static Variables

    /// The narrowest the page stands between the sides.
    public const double MinimumPageWidth = 320;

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
        var primaryRegion = layout.Sidebar;
        var secondaryRegion = layout.Regions.FirstOrDefault(region => region.Edge.IsSide && region.IsOpen && region.Edge != primaryRegion?.Edge);
        var lending = Lend(primaryRegion, layout.Region(LayoutEdge.Top));
        primary = lending.Side is null ? null : PrimarySide(lending.Side);
        primaryLends = lending.Lends;
        secondary = secondaryRegion is null ? null : SecondarySide(secondaryRegion);
        top = BarAlong(lending.Top, lending.Lead);
        bottom = BarAlong(layout.Region(LayoutEdge.Bottom), []);
    }

    #endregion

    #region Actions - Placing

    /// How the window's open edges stand, and which piece answers for what.
    public WindowPlacement Run() {
        var bars = new[] { top, bottom }.OfType<Bar>()
            .Select(bar => new LayoutEdgePlacement(bar.Region.Edge, bar.Lines, bar.Lead, [], bar.Hides, bar.IsConcealed));
        var sides = new[] { primary, secondary }.OfType<Side>()
            .Select(side => new LayoutEdgePlacement(side.Region.Edge, [.. side.Region.Items.OfType<LayoutRow>()], [],
                side == primary ? primaryLends : [], side.Hides, side.IsConcealed));
        var route = SiteRoute();
        return new([.. bars, .. sides], route?.Id, route?.Component.AskingSiteControls, LibraryEdge, LibrarySearch, NewFilesCarrier);
    }

    /// The button new files pile on, standing or held in an address field:
    /// one in sight before one whose edge hides, where files would pile
    /// unseen, and Downloads, which takes them from the Library, before it.
    private Guid? NewFilesCarrier {
        get {
            var hidden = new[] { top, bottom }.OfType<Bar>().Where(bar => bar.Hides).Select(bar => bar.Region)
                .Concat(new[] { primary, secondary }.OfType<Side>().Where(side => side.Hides).Select(side => side.Region))
                .SelectMany(region => region.Items).SelectMany(item => item.Pieces()).Select(piece => piece.Id).ToHashSet();
            return layout.Pieces()
                .SelectMany(piece => (piece.Holds ?? []).Select(held => (held.Kind, held.Id, IsHidden: hidden.Contains(piece.Id)))
                    .Prepend((piece.Kind, piece.Id, IsHidden: hidden.Contains(piece.Id))))
                .Where(button => button.Kind.Command?.CarriesNewFiles == true)
                .OrderBy(button => button.IsHidden).ThenBy(button => button.Kind.Command != LayoutCommand.ShowDownloads)
                .Select(button => (Guid?)button.Id).FirstOrDefault();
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
    private LayoutPiece? SiteRoute() {
        var sides = new[] { primary, secondary }.OfType<Side>().ToList();
        var bars = new[] { top, bottom }.OfType<Bar>().ToList();
        var owned = layout.Corners.Where(corner => corner.Owner.HoldsPieces && SideAlong(corner.Corner.Side) is not null && BarAlong(corner.Corner.Bar) is not null)
            .SelectMany(corner => corner.Items).ToList();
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

    /// How much of the window's width the side along `edge` takes from the
    /// page: its width where it shows and docks, else none.
    private double Reserve(LayoutEdge edge) {
        var side = SideAlong(edge);
        if (side is not { Docks: true }) return 0;
        if (side == primary) return side.Width;
        // The side across from the sidebar gives way so the page keeps its
        // narrowest width, though never narrower than a rail.
        var sidebar = primary is { Docks: true } ? primary.Width : 0;
        var floor = measuring.PageFloor;
        return Math.Min(side.Width, Math.Max(LayoutEdge.RailMinimumWidth, facts.Width - sidebar - floor));
    }

    #endregion

    #region Actions - Corners

    /// Who owns the corner where `side` meets `bar`: the layout's owner,
    /// except that a bar that hides gives its corner back to the side.
    private LayoutCornerOwner OwnerOf(LayoutEdge side, LayoutEdge bar, bool barHides) {
        var held = layout.Corners.FirstOrDefault(held => held.Corner.Side == side && held.Corner.Bar == bar);
        return held is null || (held.Owner == LayoutCornerOwner.Bar && barHides) ? LayoutCornerOwner.Side : held.Owner;
    }

    #endregion

    #region Actions - Sides

    private Side PrimarySide(LayoutRegion region) {
        var isRail = LayoutEdge.IsRailWidth(region.Extent);
        var width = isRail ? region.Extent : Math.Max(facts.SidebarWidth, measuring.LeastWideWidth(region));
        var shows = facts.SidebarShown && !facts.PageOnly;
        return new(region, width, isRail, shows && facts.SidebarDocked, !shows, IsConcealed: !shows);
    }

    private Side SecondarySide(LayoutRegion region) {
        var isRail = LayoutEdge.IsRailWidth(region.Extent);
        var width = isRail ? region.Extent : Math.Max(region.Extent, measuring.LeastWideWidth(region));
        var hides = Conceals(region) || region.AutoHides;
        return new(region, width, isRail, !hides, hides, Conceals(region));
    }

    /// Whether the edge `region` stands along is out of the way for now:
    /// for the page only, or with the sidebar.
    private bool Conceals(LayoutRegion region) => facts.PageOnly || (!facts.SidebarShown && region.HidesWithSidebar);

    private Side? SideAlong(LayoutEdge edge) => new[] { primary, secondary }.OfType<Side>().FirstOrDefault(side => side.Region.Edge == edge);

    #endregion

    #region Actions - Bars

    private Bar? BarAlong(LayoutRegion region, IReadOnlyList<LayoutPiece> lead) {
        var rows = region.Items.OfType<LayoutRow>().ToList();
        if (rows.Count == 0) return null;
        var hides = BarHides(region);
        var lines = rows.Count == 1 ? Wrapped(rows[0], ColumnsAcross(RowBand(region.Edge, hides, lead))) : rows;
        return new Bar(region, rows, lines, lead, hides, Conceals(region));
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
        return !ownsCorner && (Conceals(region) || (region.AutoHides && !region.StartsWithWindowButtons()));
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
        if (side.Edge == LayoutEdge.Leading && !row.StartsWithWindowButtons) return new(dropped, topRegion, lends, lends);
        if (facts.SidebarShown) return none with { Lends = lends };
        var own = row.Items.TakeWhile(item => item.IsWindowButtons).Count();
        var lentRow = row with { Items = [.. row.Items.Take(own), .. lent, .. row.Items.Skip(own)] };
        var index = topRegion.Items.ToList().IndexOf(row);
        return new(dropped, topRegion with { Items = [.. topRegion.Items.Select((item, at) => at == index ? lentRow : item)] }, [],
            lends);
    }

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

    #endregion
}
