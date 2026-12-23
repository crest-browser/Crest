using CrestCore.Contracts;

namespace CrestCore.Application;

/// Stands a window's layout at its size: which rows each bar and the sidebar
/// draw, what the top bar holds or takes for a sidebar that hides, what
/// hides until the pointer reaches it, where each edge, corner and the page
/// stand, how each component sizes there, and which piece answers for the
/// window's page, Library and downloads. It changes nothing, so a window
/// asks as it is resized.
internal sealed partial class WindowLayoutPass {
    #region Types

    /// The sidebar's side and the top bar once the bar takes the pieces the
    /// side leads with that keep the window's corner: held in the corner at
    /// the bar's start, or lent to its row while the sidebar hides. `Lends`
    /// holds those pieces whether or not the bar has them now.
    private sealed record Lending(LayoutRegion? Side, LayoutRegion Top, IReadOnlyList<LayoutPiece> Lead,
        IReadOnlyList<LayoutPiece> Lends);

    #endregion

    #region Variables

    private readonly DeviceLayout layout;
    private readonly WindowFacts facts;
    private readonly LayoutFrame window;
    private readonly LayoutMeasuring measuring;
    private readonly WindowSide? primary;
    private readonly IReadOnlyList<LayoutPiece> primaryLends;
    private readonly WindowSide? secondary;
    private readonly LayoutGrid barGrid;
    private readonly WindowBar? top;
    private readonly WindowBar? bottom;

    #endregion

    #region Constructors

    public WindowLayoutPass(DeviceLayout layout, WindowFacts facts) {
        this.layout = layout;
        this.facts = facts;
        window = new LayoutFrame(0, 0, facts.Width, facts.Height);
        var primaryRegion = layout.Sidebar;
        var secondaryRegion = layout.Regions.FirstOrDefault(region => region.Edge.IsSide && region.IsOpen && region.Edge != primaryRegion?.Edge);
        var lending = Lend(primaryRegion, layout.Region(LayoutEdge.Top));
        // The sidebar stands without what it gives the top bar, and is as
        // narrow as what it keeps lets it.
        var regions = layout.Regions.Select(region => region.Edge == lending.Side?.Edge ? lending.Side : region);
        measuring = new LayoutMeasuring(layout with { Regions = [.. regions] }, facts.ColumnGap);
        primary = lending.Side is null ? null : PrimarySide(lending.Side);
        primaryLends = lending.Lends;
        secondary = secondaryRegion is null ? null : SecondarySide(secondaryRegion);
        barGrid = primary is { IsRail: false } ? LayoutGrid.Across(primary.Width, facts.ColumnGap) : LayoutGrid.Standard(facts.ColumnGap);
        top = BarAlong(lending.Top, lending.Lead);
        bottom = BarAlong(layout.Region(LayoutEdge.Bottom), []);
    }

    #endregion

    #region Actions - Placing

    /// How the window's open edges, its corners and its page stand, how each
    /// component sizes there, and which piece answers for what.
    public WindowPlacement Run() {
        var bars = new[] { top, bottom }.OfType<WindowBar>().Select(bar => bar.Placed(window, barGrid));
        var sides = new[] { primary, secondary }.OfType<WindowSide>().Select(side =>
            side.Placed(window, Taken(side, LayoutEdge.Top), Taken(side, LayoutEdge.Bottom), side == primary ? primaryLends : []));
        IReadOnlyList<LayoutEdgePlacement> edges = [.. bars, .. sides];
        IReadOnlyList<LayoutCornerPlacement> corners = [.. LayoutCorner.All.Select(Corner).OfType<LayoutCornerPlacement>()];
        var route = SiteRoute();
        return new(edges, route?.Id, route?.Component.AskingSiteControls, LibraryEdge, LibrarySearch, NewFilesCarrier, corners, Stage,
            barGrid.Facts, measuring.Measures(), Sizings(edges, corners, route));
    }

    /// The page's room between the edges that take some, whether the address
    /// field stands on show, and whether the Library opens over the page.
    private LayoutStage Stage {
        get {
            var page = window.Inset(top?.Reserve ?? 0, SideAlong(LayoutEdge.Leading)?.Reserve ?? 0, bottom?.Reserve ?? 0,
                SideAlong(LayoutEdge.Trailing)?.Reserve ?? 0);
            var shown = new[] { top, bottom }.OfType<WindowBar>().Where(bar => !bar.IsConcealed).SelectMany(bar => bar.Region.Items)
                .Concat(new[] { primary, secondary }.OfType<WindowSide>().Where(side => !side.IsRail && !side.IsConcealed)
                    .SelectMany(side => side.Region.Items))
                .Concat(OwnCornerItems);
            return new(page, shown.SelectMany(item => item.Pieces()).Any(piece => piece.Kind.HoldsButtons), primary?.PagesSpace != true);
        }
    }

    /// The button new files pile on, standing or held in an address field:
    /// one in sight before one whose edge hides, where files would pile
    /// unseen, and Downloads, which takes them from the Library, before it.
    private Guid? NewFilesCarrier {
        get {
            var hidden = new[] { top, bottom }.OfType<WindowBar>().Where(bar => bar.Hides).Select(bar => bar.Region)
                .Concat(new[] { primary, secondary }.OfType<WindowSide>().Where(side => side.Hides).Select(side => side.Region))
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
            if (primary is not { PagesSpace: true }) return null;
            return primary.Region.Items.SelectMany(item => item.Pieces()).FirstOrDefault(piece => piece.Kind.HoldsButtons)?.Id;
        }
    }

    /// The component a page's prompts ask from: a Site Controls piece of its
    /// own where it shows, down a side, in a bar that shows or in a corner
    /// of its own; else the address field where it stands as a field, which
    /// carries the Site Controls, in a bar, a wide side or a corner of its
    /// own; else a Site Controls piece wherever it stands.
    private LayoutPiece? SiteRoute() {
        var sides = new[] { primary, secondary }.OfType<WindowSide>().ToList();
        var bars = new[] { top, bottom }.OfType<WindowBar>().ToList();
        var owned = OwnCornerItems.ToList();
        static IEnumerable<LayoutPiece> Pieces(IEnumerable<LayoutItem> items) => items.SelectMany(item => item.Pieces());
        var shown = Pieces([.. sides.SelectMany(side => side.Region.Items), .. bars.Where(bar => !bar.Hides).SelectMany(bar => bar.Region.Items), .. owned]);
        var fields = Pieces([.. sides.Where(side => !side.IsRail).SelectMany(side => side.Region.Items), .. bars.SelectMany(bar => bar.Region.Items), .. owned]);
        return shown.FirstOrDefault(piece => piece.Kind.AsksForSite) ?? fields.FirstOrDefault(piece => piece.Kind.HoldsButtons)
            ?? layout.Pieces().FirstOrDefault(piece => piece.Kind.AsksForSite);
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
            foreach (var side in new[] { primary, secondary }.OfType<WindowSide>())
                if (side.Region.Items.SelectMany(item => item.Pieces()).Any(Opens)) return side.Region.Edge;
            foreach (var bar in new[] { top, bottom }.OfType<WindowBar>()) {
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

    #endregion

    #region Actions - Corners

    /// Who owns the corner where `side` meets `bar`: the layout's owner,
    /// except that a bar that hides gives its corner back to the side.
    private LayoutCornerOwner OwnerOf(LayoutEdge side, LayoutEdge bar, bool barHides) {
        var held = layout.Corners.FirstOrDefault(held => held.Corner.Side == side && held.Corner.Bar == bar);
        return held is null || (held.Owner == LayoutCornerOwner.Bar && barHides) ? LayoutCornerOwner.Side : held.Owner;
    }

    /// How `corner` stands where its side and its bar are both open, or null
    /// where either is closed.
    private LayoutCornerPlacement? Corner(LayoutCorner corner) {
        if (SideAlong(corner.Side) is not { } side || BarAlong(corner.Bar) is not { } bar) return null;
        var owner = OwnerOf(corner.Side, corner.Bar, bar.Hides);
        var row = owner.HoldsPieces
            ? new LayoutRow(corner.RowId, layout.Corners.First(held => held.Corner == corner).Items) : null;
        return new(corner, owner, corner.Side.Strip(corner.Bar.Strip(window, bar.Depth), side.Width), row);
    }

    /// What the corners of their own hold where their side and their bar are
    /// both open.
    private IEnumerable<LayoutItem> OwnCornerItems =>
        layout.Corners.Where(corner => corner.Owner.HoldsPieces && SideAlong(corner.Corner.Side) is not null && BarAlong(corner.Corner.Bar) is not null)
            .SelectMany(corner => corner.Items);

    /// How far `side` stops short of the window's edge at `edge`: past the
    /// bar there where the bar or a corner of its own holds the corner, and
    /// past a top bar on show while the sidebar floats over the page or is
    /// away, as the bar then runs over the side's place.
    private double Taken(WindowSide side, LayoutEdge edge) {
        if (BarAlong(edge) is not { } bar) return 0;
        var floats = side == primary && !side.Docks && edge == LayoutEdge.Top && !bar.Hides;
        return floats || OwnerOf(side.Region.Edge, edge, bar.Hides).TakesFromSide ? bar.Depth : 0;
    }

    #endregion

    #region Actions - Sides

    /// The sidebar, which stands beside the page while the window docks it,
    /// as it may bring it back while it shows its page only.
    private WindowSide PrimarySide(LayoutRegion region) {
        var least = measuring.LeastWideWidth(region);
        var width = region.IsRail ? region.Extent : Math.Max(facts.SidebarWidth, least);
        var shows = facts.SidebarShown && !facts.PageOnly;
        return new(region, width, width, least, facts.ColumnGap, Docks: facts.SidebarShown && facts.SidebarDocked, Hides: !shows,
            IsConcealed: !shows);
    }

    /// The side across from the sidebar, which gives way so the page keeps
    /// its narrowest width, though never narrower than a rail.
    private WindowSide SecondarySide(LayoutRegion region) {
        var least = measuring.LeastWideWidth(region);
        var width = region.IsRail ? region.Extent : Math.Max(region.Extent, least);
        var room = facts.Width - (primary?.Reserve ?? 0) - measuring.PageFloor;
        var hides = Conceals(region) || region.AutoHides;
        return new(region, width, Math.Min(width, Math.Max(LayoutEdge.RailMinimumWidth, room)), least, facts.ColumnGap, Docks: !hides, hides,
            Conceals(region));
    }

    /// Whether the edge `region` stands along is out of the way for now:
    /// for the page only, or with the sidebar.
    private bool Conceals(LayoutRegion region) => facts.PageOnly || (!facts.SidebarShown && region.HidesWithSidebar);

    private WindowSide? SideAlong(LayoutEdge edge) => new[] { primary, secondary }.OfType<WindowSide>().FirstOrDefault(side => side.Region.Edge == edge);

    #endregion

    #region Actions - Bars

    /// The bar along `region`, or null where it is closed. Its rows stand
    /// past the side where it stops beside it, past a corner that holds
    /// pieces of its own, and past what it holds in the window's corner.
    private WindowBar? BarAlong(LayoutRegion region, IReadOnlyList<LayoutPiece> lead) {
        var rows = region.Items.OfType<LayoutRow>().ToList();
        if (rows.Count == 0) return null;
        var hides = BarHides(region);
        var leadWidth = LeadWidth(lead);
        var start = Math.Max(BarEnd(region.Edge, LayoutEdge.Leading, hides), leadWidth - LayoutGrid.Inset);
        var end = BarEnd(region.Edge, LayoutEdge.Trailing, hides);
        var lines = rows.Count == 1 ? Wrapped(rows[0], ColumnsAcross(Math.Max(0, facts.Width - start - end))) : rows;
        return new WindowBar(region, rows, lines, lead, leadWidth, start, end, hides, Conceals(region));
    }

    private WindowBar? BarAlong(LayoutEdge edge) => edge == LayoutEdge.Top ? top : edge == LayoutEdge.Bottom ? bottom : null;

    /// Whether the bar along `region` hides until the pointer reveals it: as
    /// its region says, or for now with the sidebar or for the page only,
    /// unless the layout keeps it shown. A top bar takes the window's
    /// buttons it starts with along, as the sidebar does.
    private bool BarHides(LayoutRegion region) => !layout.KeepsShown(region.Edge) && (Conceals(region) || region.AutoHides);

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

    /// How much of the window's width a bar gives up toward `end`: a corner
    /// of its own that stands there, none where it reaches over the side,
    /// else what the side takes from the page.
    private double BarEnd(LayoutEdge bar, LayoutEdge end, bool hides) {
        var side = SideAlong(end);
        if (side is null) return 0;
        var owner = OwnerOf(end, bar, hides);
        return owner.HoldsPieces ? side.Width : owner.TakesFromSide ? 0 : side.Reserve;
    }

    /// How wide the pieces a top bar holds in the window's corner stand,
    /// with the room before them and a gap after each: nothing where it
    /// holds none.
    private double LeadWidth(IReadOnlyList<LayoutPiece> lead) =>
        lead.Count == 0 ? 0 : LayoutGrid.Inset + lead.Sum(piece => piece.Component.FullWidth(barGrid) + barGrid.Gap);

    /// How many of the bars' columns fit across `width`.
    private int ColumnsAcross(double width) =>
        Math.Max(1, (int)Math.Floor((width - 2 * LayoutGrid.Inset + barGrid.Gap) / Math.Max(1, barGrid.Pitch)));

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
