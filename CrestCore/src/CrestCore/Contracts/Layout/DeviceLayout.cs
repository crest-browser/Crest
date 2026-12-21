using System.Security.Cryptography;
using System.Text;

namespace CrestCore.Contracts;

#region Types

/// One edge of the window and what it holds. A side's `Extent` is its width
/// in points, zero when closed; a bar's is its row count, which its rows
/// match. `AutoHides` keeps the edge out of the way until the pointer reaches
/// it or a command shows it. `HidesWithSidebar` takes the edge out of the way
/// with the sidebar too, while the sidebar is hidden.
public sealed record LayoutRegion(LayoutEdge Edge, double Extent, bool AutoHides, IReadOnlyList<LayoutItem> Items,
    bool HidesWithSidebar = false) {
    #region Static Variables

    /// The most pieces and kept items one edge holds, in its rows or not.
    internal const int MaximumItems = 24;

    #endregion

    #region Variables

    /// Whether the region shows at all.
    internal bool IsOpen => Edge.IsSide ? Extent > 0 : Items.Count > 0;

    /// Whether the region is a side drawn as a rail of icons.
    internal bool IsRail => Edge.IsSide && LayoutEdge.IsRailWidth(Extent);

    #endregion

    #region Actions - Checking

    /// The first rule the region breaks, counting its pieces into `kinds` and
    /// identities into `identities`, or null.
    internal LayoutProblem? Problem(List<LayoutPieceKind> kinds, HashSet<Guid> identities) {
        if (Edge.IsSide && !LayoutEdge.IsSideWidth(Extent)) return LayoutProblem.SideWidth;
        if (!Edge.IsSide && Items.Count > LayoutEdge.MaximumBarRows) return LayoutProblem.TooManyRows;
        if (Edge.IsSide && Extent == 0 && Items.Count > 0) return LayoutProblem.ClosedEdgeHoldsPieces;
        if (Items.Sum(item => item.Descendants().Count(inner => inner is not LayoutRow)) > MaximumItems) return LayoutProblem.TooManyPieces;
        var place = new LayoutPlace(Edge, InSideColumn: Edge.IsSide, InRail: IsRail, InRow: false);
        foreach (var item in Items) {
            if (!Edge.IsSide && item is not LayoutRow) return LayoutProblem.BarHoldsRows;
            if (item.Problem(place, kinds, identities) is { } problem) return problem;
        }
        return null;
    }

    /// Whether the window buttons stand where they may: first in this
    /// region's first row, which a bar must be the top one and a side must be
    /// wide for.
    internal bool StartsWithWindowButtons() {
        if (Edge.IsSide ? Extent < LayoutEdge.WideMinimumWidth : Edge != LayoutEdge.Top) return false;
        return Items.FirstOrDefault() is LayoutRow { Items: [LayoutPiece { Kind: var kind }, ..] } && kind == LayoutPieceKind.WindowButtons;
    }

    /// The region without a side's empty rows of buttons, and a bar's
    /// extent its rows. A bar keeps a row it holds nothing in, and a side
    /// its width while it holds nothing, as room to drop pieces in, until a
    /// person closes them. Nothing a person placed is dropped.
    internal LayoutRegion Pruned() {
        if (!Edge.IsSide) return this with { Extent = Items.Count };
        return this with { Items = [.. Items.Select(item => item.Pruned()).OfType<LayoutItem>()] };
    }

    #endregion

    #region Actions - Equality

    public bool Equals(LayoutRegion? other) =>
        other is not null && Edge == other.Edge && Extent.Equals(other.Extent) && AutoHides == other.AutoHides
        && HidesWithSidebar == other.HidesWithSidebar && Items.SequenceEqual(other.Items);

    public override int GetHashCode() => HashCode.Combine(Edge, Extent, AutoHides, HidesWithSidebar, Items.Count);

    #endregion
}

/// One corner of the window and what holds it: its side, its bar, or the
/// corner itself, which then holds `Items`, pieces in a row. A corner its
/// side holds holds nothing of its own.
public sealed record LayoutCornerRegion(LayoutCorner Corner, LayoutCornerOwner Owner, IReadOnlyList<LayoutItem> Items) {
    #region Actions - Checking

    /// The first rule the corner breaks in `layout`, counting its pieces
    /// into `kinds` and identities into `identities`, or null. A corner holds
    /// pieces only as a section of its own, which stands only where its side
    /// is open and wide enough to hold a row, and its bar is open.
    internal LayoutProblem? Problem(DeviceLayout layout, List<LayoutPieceKind> kinds, HashSet<Guid> identities) {
        if (!Owner.HoldsPieces && Items.Count > 0) return LayoutProblem.CornerPlace;
        var side = layout.Region(Corner.Side);
        if (Owner.HoldsPieces && !(side.IsOpen && !side.IsRail && layout.Region(Corner.Bar).IsOpen))
            return LayoutProblem.CornerPlace;
        if (Items.Count > LayoutRow.MaximumItems) return LayoutProblem.TooManyPieces;
        var place = new LayoutPlace(Corner.Bar, InSideColumn: false, InRail: false, InRow: true);
        foreach (var item in Items)
            if (item.Problem(place, kinds, identities) is { } problem) return problem;
        return null;
    }

    /// Whether the window buttons stand first in this corner, a top one of
    /// its own.
    internal bool StartsWithWindowButtons() =>
        Owner.HoldsPieces && Corner.Bar == LayoutEdge.Top && Items.FirstOrDefault() is LayoutPiece { Kind: var kind }
            && kind == LayoutPieceKind.WindowButtons;

    #endregion

    #region Actions - Equality

    public bool Equals(LayoutCornerRegion? other) =>
        other is not null && Corner == other.Corner && Owner == other.Owner && Items.SequenceEqual(other.Items);

    public override int GetHashCode() => HashCode.Combine(Corner, Owner, Items.Count);

    #endregion
}

#endregion

/// How this device lays out a browser window's chrome: four edges around the
/// page, each holding pieces, and the corners where they meet, each held by
/// its side unless `Corners` gives it to its bar or to itself. It is
/// device-local and never synced.
///
/// `Revision` counts every change, so an editor that read an older revision
/// cannot overwrite a newer one. Until the person first customizes it, the
/// layout is the one today's settings describe (`IsCustomized` false), which
/// follows them as they change. `IsReadOnly` marks a layout a later build
/// wrote, which this build shows as today's settings describe and never
/// overwrites. `Schema` is the version of the document's shape.
public sealed partial record DeviceLayout(int Schema, long Revision, bool IsCustomized, bool IsReadOnly, IReadOnlyList<LayoutRegion> Regions,
    IReadOnlyList<LayoutCornerRegion> Corners) {
    #region Static Variables

    /// The document shape this build reads and writes.
    public const int CurrentSchema = 1;

    /// The highest revision a layout may reach: the largest whole number every
    /// platform's reader keeps exactly. A layout there takes no more changes.
    public const long MaximumRevision = 9_007_199_254_740_991;

    /// The identities of the Site Controls and Copy Link an address field
    /// holds as today's, the same each time, so an edit made to one stays
    /// attached to it. A layout holds one address field.
    private static readonly Guid StandardSiteControls = new("8E1B6C1A-3F0D-4C52-9A0B-5D1B2E7C4F10");
    private static readonly Guid StandardCopyLink = new("8E1B6C1A-3F0D-4C52-9A0B-5D1B2E7C4F11");

    #endregion

    #region Actions - Regions

    /// The region at `edge`, or a closed one where the layout holds none.
    public LayoutRegion Region(LayoutEdge edge) => Regions.FirstOrDefault(region => region.Edge == edge) ?? new(edge, 0, false, []);

    /// The corner `corner` as the layout holds it: its side's unless the
    /// layout gives it away.
    public LayoutCornerRegion Corner(LayoutCorner corner) =>
        Corners.FirstOrDefault(held => held.Corner == corner) ?? new(corner, LayoutCornerOwner.Side, []);

    /// Every piece the layout holds, in edge order, then its corners'.
    internal IEnumerable<LayoutPiece> Pieces() =>
        Regions.SelectMany(region => region.Items.SelectMany(item => item.Pieces()))
            .Concat(Corners.SelectMany(corner => corner.Items.SelectMany(item => item.Pieces())));

    /// Whether a window keeps `piece` in view however little room its row
    /// has: what every layout must keep, the site's controls, and the address
    /// field where no site controls stand on their own.
    internal bool KeepsInView(LayoutPiece piece) =>
        piece.Kind.IsRequired || piece.Kind == LayoutPieceKind.SiteControls
            || (piece.Kind == LayoutPieceKind.AddressField && !Pieces().Any(held => held.Kind == LayoutPieceKind.SiteControls));

    /// Every item the layout holds, rows' items too, its corners' among them.
    internal IEnumerable<LayoutItem> Descendants() =>
        Regions.SelectMany(region => region.Items).Concat(Corners.SelectMany(corner => corner.Items))
            .SelectMany(item => item.Descendants());

    #endregion

    #region Actions - Checking

    /// The first rule this layout breaks, or null when it may be kept. The
    /// whole layout is checked, not only what changed.
    public LayoutProblem? Problem() {
        if (EdgeProblem() is { } missing) return missing;
        List<LayoutPieceKind> kinds = [];
        HashSet<Guid> identities = [];
        foreach (var region in Regions)
            if (region.Problem(kinds, identities) is { } problem) return problem;
        foreach (var corner in Corners)
            if (corner.Problem(this, kinds, identities) is { } problem) return problem;
        if (kinds.GroupBy(kind => kind).Any(group => !group.Key.AllowsMany && group.Count() > 1)) return LayoutProblem.RepeatedPiece;
        if (!kinds.Contains(LayoutPieceKind.OpenTabs)) return LayoutProblem.MissingOpenTabs;
        if (!kinds.Contains(LayoutPieceKind.WindowButtons)) return LayoutProblem.MissingWindowButtons;
        if (!kinds.Contains(LayoutPieceKind.Widgets)) return LayoutProblem.MissingWidgets;
        // A rail draws the address field as a search button, which shows no
        // site's requests. A field that names the buttons it holds shows
        // them through the Site Controls it holds, which count as placed.
        static bool CarriesRoute(LayoutPiece piece) => piece.Kind == LayoutPieceKind.AddressField && piece.Holds is null;
        var fieldShowsRequests = Regions.Any(region => !region.IsRail && region.Items.Any(item => item.Pieces().Any(CarriesRoute)))
            || Corners.Any(corner => corner.Items.Any(item => item.Pieces().Any(CarriesRoute)));
        if (!fieldShowsRequests && !kinds.Contains(LayoutPieceKind.SiteControls)) return LayoutProblem.MissingSiteRoute;
        if (!Regions.Any(region => region.StartsWithWindowButtons() && ReachesWindowTop(region))
            && !Corners.Any(corner => corner.StartsWithWindowButtons()))
            return LayoutProblem.WindowButtonsPlace;
        return null;
    }

    /// Whether `region` reaches the window's top: a bar does, and so does a
    /// side that holds its top corner, or gives it to a top bar that holds
    /// nothing.
    private bool ReachesWindowTop(LayoutRegion region) {
        if (!region.Edge.IsSide) return true;
        var corner = Corner(LayoutCorner.All.First(corner => corner.Side == region.Edge && corner.Bar == LayoutEdge.Top));
        return !corner.Owner.TakesFromSide || (!corner.Owner.HoldsPieces && !Region(LayoutEdge.Top).IsOpen);
    }

    /// `MissingEdge` unless the layout holds each edge exactly once and each
    /// corner at most once, as it comes, before anything is pruned.
    internal LayoutProblem? EdgeProblem() =>
        Regions.Count != LayoutEdge.All.Count || LayoutEdge.All.Any(edge => Regions.Count(region => region.Edge == edge) != 1)
            || LayoutCorner.All.Any(corner => Corners.Count(held => held.Corner == corner) > 1)
            ? LayoutProblem.MissingEdge : null;

    /// This layout without a side's empty rows, every bar sized to its rows,
    /// and only the corners its sides don't hold between a side and a bar
    /// still open: what an edit keeps once it is done. A
    /// corner whose side or bar closes goes back to its side, so the bar
    /// opens again beside a side that reaches the corner; one that still
    /// holds pieces stays, for the check to refuse.
    internal DeviceLayout Pruned() {
        var regions = LayoutEdge.All.Select(edge => Region(edge).Pruned()).ToList();
        bool IsOpen(LayoutEdge edge) => regions.First(region => region.Edge == edge).IsOpen;
        return this with {
            Regions = regions,
            Corners = [.. LayoutCorner.All.Select(Corner).Where(corner => corner.Items.Count > 0
                || (corner.Owner != LayoutCornerOwner.Side && IsOpen(corner.Corner.Side) && IsOpen(corner.Corner.Bar)))]
        };
    }

    #endregion

    #region Actions - Held buttons

    /// This layout with each address field that names no buttons of its own
    /// given today's, at its end: Copy Link where `showsCopyLink`, then the
    /// Site Controls, each unless the layout places one of its own. A field
    /// that names them keeps them, so an edit moves the button a field
    /// shows and keeps the others.
    internal DeviceLayout NamingHolds(bool showsCopyLink) {
        var fields = Pieces().Where(piece => piece.Kind.HoldsButtons && piece.Holds is null).ToList();
        if (fields.Count == 0) return this;
        var placed = Pieces().Select(piece => piece.Kind).ToHashSet();
        List<LayoutHeldButton> holds = [];
        if (showsCopyLink && !placed.Contains(LayoutPieceKind.CopyLink))
            holds.Add(new(StandardCopyLink, LayoutPieceKind.CopyLink, Leads: false, ShowsOnHover: false));
        if (!placed.Contains(LayoutPieceKind.SiteControls))
            holds.Add(new(StandardSiteControls, LayoutPieceKind.SiteControls, Leads: false, ShowsOnHover: false));
        return fields.Aggregate(this, (layout, field) => layout.Resizing(field with { Holds = holds }));
    }

    #endregion

    #region Actions - Compatibility

    /// The layout today's settings describe, at `revision`: the sidebar on
    /// its side holding the window buttons, navigation, address field,
    /// pinned extensions, pins,
    /// the Space's title over its tabs, the widgets, and the Library, Space
    /// switcher and Space manager, or with the address bar on top, a top bar holding navigation
    /// and the field. A top bar beside a sidebar on the right starts with
    /// the window buttons, which stay in the window's left corner. Its
    /// pieces keep the same identities each time, so an editor's changes
    /// stay attached to them.
    public static DeviceLayout Compatible(DeviceAppearance appearance, long revision) {
        ArgumentNullException.ThrowIfNull(appearance);
        var primary = appearance.SidebarOnRight ? LayoutEdge.Trailing : LayoutEdge.Leading;
        var other = primary == LayoutEdge.Leading ? LayoutEdge.Trailing : LayoutEdge.Leading;
        var onTop = appearance.AddressBarPlacement.ShowsBarInPageCards;
        var barHoldsWindowButtons = onTop && appearance.SidebarOnRight;
        List<LayoutItem> lights = barHoldsWindowButtons ? [] : [Piece(LayoutPieceKind.WindowButtons)];
        lights.AddRange([Piece(LayoutPieceKind.SidebarButton), Piece(LayoutPieceKind.FlexibleSpace, seed: "space")]);
        if (!onTop) lights.AddRange([Piece(LayoutPieceKind.Back), Piece(LayoutPieceKind.Forward), Piece(LayoutPieceKind.Reload)]);
        List<LayoutItem> side = [Row("lights", [.. lights])];
        if (!onTop) {
            side.AddRange([
                Piece(LayoutPieceKind.AddressField, inSideColumn: true), Piece(LayoutPieceKind.PinnedExtensions, inSideColumn: true)
            ]);
        }
        side.AddRange([
            Piece(LayoutPieceKind.PinnedTabs, inSideColumn: true), Piece(LayoutPieceKind.OpenTabs, inSideColumn: true),
            Piece(LayoutPieceKind.Widgets, inSideColumn: true),
            Row("foot", Piece(LayoutPieceKind.Library), Piece(LayoutPieceKind.SpaceSwitcher), Piece(LayoutPieceKind.SpaceManager))
        ]);
        List<LayoutItem> bar = barHoldsWindowButtons ? [Piece(LayoutPieceKind.WindowButtons)] : [];
        bar.AddRange([
            Piece(LayoutPieceKind.Back), Piece(LayoutPieceKind.Forward), Piece(LayoutPieceKind.Reload),
            Piece(LayoutPieceKind.AddressField), Piece(LayoutPieceKind.PinnedExtensions)
        ]);
        List<LayoutItem> top = onTop ? [Row("bar", [.. bar])] : [];
        return new(CurrentSchema, revision, IsCustomized: false, IsReadOnly: false, [
            new(primary, LayoutEdge.StandardSideWidth, false, side),
            new(LayoutEdge.Top, top.Count, false, top),
            new(LayoutEdge.Bottom, 0, false, []),
            new(other, 0, false, [])
        ], []);
    }

    /// A piece of the compatible layout, which keeps its identity every time
    /// it is made: the one `seed`, its kind's name unless given, names.
    private static LayoutPiece Piece(LayoutPieceKind kind, bool inSideColumn = false, string? seed = null) =>
        kind.Placed(CompatibleIdentity(seed ?? kind.Name), inSideColumn);

    private static LayoutRow Row(string name, params LayoutItem[] items) => new(CompatibleIdentity("row." + name), items);

    /// The identity the compatible layout gives what it names `name`.
    private static Guid CompatibleIdentity(string name) =>
        new(SHA256.HashData(Encoding.UTF8.GetBytes("crest.layout.compatible." + name)).AsSpan(0, 16));

    #endregion

    #region Actions - Equality

    public bool Equals(DeviceLayout? other) =>
        other is not null && Schema == other.Schema && Revision == other.Revision && IsCustomized == other.IsCustomized
            && IsReadOnly == other.IsReadOnly && Regions.SequenceEqual(other.Regions) && Corners.SequenceEqual(other.Corners);

    public override int GetHashCode() => HashCode.Combine(Schema, Revision, IsCustomized, Regions.Count, Corners.Count);

    #endregion
}
