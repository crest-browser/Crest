using CrestCore.Application;

namespace CrestCore.Contracts;

/// Bringing a kept layout up to this build's rules. The rules move from one
/// build to the next: a size narrows, a piece becomes one every layout keeps,
/// an edge is added. A person's layout made under the old ones changes only
/// where it has to, and is never thrown away for it.
public sealed partial record DeviceLayout {
    #region Actions - Repairing

    /// This layout as this build's rules allow it, or as it is where it
    /// breaks none: every edge there, each side at the nearest width it may
    /// keep, each piece at the nearest size where it stands, what may stand
    /// only once standing once, and every piece a layout keeps placed.
    internal DeviceLayout Repaired() {
        if (Problem() is null) return this;
        HashSet<LayoutPieceKind> placed = [];
        var layout = this with { Regions = [.. LayoutEdge.All.Select(edge => Repaired(Region(edge), placed))] };
        layout = layout with { Corners = [.. Corners.Select(corner => layout.Repaired(corner, placed))] };
        foreach (var kind in LayoutPieceKind.All.Where(kind => kind.IsRequired && !placed.Contains(kind))) layout = layout.Placing(kind);
        layout = layout.LeadingWithWindowButtons();
        if (layout.Problem() == LayoutProblem.MissingSiteRoute) layout = layout.Placing(LayoutPieceKind.SiteControls);
        return layout.Pruned();
    }

    /// The layout with each piece `earlier` picks at least the size it starts
    /// at where it stands: one saved while its size was the least it took,
    /// which would hide what it showed now that it is the most.
    internal DeviceLayout Raising(Func<LayoutPiece, bool> earlier) {
        var layout = this;
        foreach (var region in Regions)
            foreach (var item in region.Items) {
                var isAcross = item is LayoutRow || !region.Edge.IsSide;
                foreach (var piece in item.Pieces().Where(earlier))
                    layout = layout.Raising(piece, isAcross ? piece.Kind.Bar : region.IsRail ? piece.Kind.Rail : piece.Kind.Side);
            }
        foreach (var piece in Corners.SelectMany(corner => corner.Items).SelectMany(item => item.Pieces()).Where(earlier))
            layout = layout.Raising(piece, piece.Kind.Bar);
        return layout;
    }

    private DeviceLayout Raising(LayoutPiece piece, LayoutSpan? span) =>
        span is null || piece.Units >= span.Standard ? this : Resizing(piece with { Units = span.Standard });

    /// `region` at a width or a depth it may keep, holding each of its items
    /// as it may stand there, `placed` the kinds the layout holds so far.
    private static LayoutRegion Repaired(LayoutRegion region, HashSet<LayoutPieceKind> placed) {
        if (!region.Edge.IsSide) {
            var rows = region.Items.Select(item => item as LayoutRow ?? new LayoutRow(Guid.NewGuid(), [item])).ToList();
            var kept = rows.Take(LayoutEdge.MaximumBarRows).ToList();
            if (rows.Count > kept.Count) kept[^1] = kept[^1] with { Items = [.. rows.Skip(kept.Count - 1).SelectMany(row => row.Items)] };
            return region with { Items = [.. kept.Select(row => Repaired(row, new(region.Edge, false, false, InRow: true), placed))], Extent = kept.Count };
        }
        var extent = LayoutEdge.SettledSideWidth(region.Extent);
        if (extent == 0 && region.Items.Count > 0) extent = LayoutEdge.StandardSideWidth;
        var place = new LayoutPlace(region.Edge, InSideColumn: true, InRail: LayoutEdge.IsRailWidth(extent), InRow: false);
        return region with { Extent = extent, Items = [.. region.Items.Select(item => Repaired(item, place, placed)).OfType<LayoutItem>()] };
    }

    /// `corner`, which holds pieces only while it is one of its own between
    /// a wide side and a bar that are both open; its pieces go otherwise, as
    /// the pieces every layout keeps are placed again.
    private LayoutCornerRegion Repaired(LayoutCornerRegion corner, HashSet<LayoutPieceKind> placed) {
        var side = Region(corner.Corner.Side);
        var stands = corner.Owner.HoldsPieces && side.IsOpen && !side.IsRail && Region(corner.Corner.Bar).IsOpen;
        if (!stands) return corner.Owner.HoldsPieces ? new(corner.Corner, LayoutCornerOwner.Side, []) : corner with { Items = [] };
        var row = Repaired(new LayoutRow(Guid.Empty, corner.Items), new(corner.Corner.Bar, false, false, InRow: true), placed);
        return corner with { Items = row.Items };
    }

    private static LayoutRow Repaired(LayoutRow row, LayoutPlace place, HashSet<LayoutPieceKind> placed) => row with {
        Items = [.. row.Items.SelectMany(item => item is LayoutRow inner ? inner.Items : [item])
            .Select(item => Repaired(item, place, placed)).OfType<LayoutItem>().Take(LayoutRow.MaximumItems)]
    };

    /// `item` as it may stand at `place`, or null where it may not stand
    /// there at all, or stands elsewhere already and may stand only once.
    private static LayoutItem? Repaired(LayoutItem item, LayoutPlace place, HashSet<LayoutPieceKind> placed) {
        if (item is LayoutRow row) return Repaired(row, place with { InSideColumn = false, InRow = true }, placed);
        if (item is not LayoutPiece piece) return item;
        if (!piece.Kind.AllowsMany && placed.Contains(piece.Kind)) return null;
        if (piece.Component.Sparing(placed) is not { } spared) return null;
        piece = spared;
        // Its own kind and those of the buttons it shows.
        List<LayoutPieceKind> kinds = [];
        if (piece.Problem(place, kinds, []) is not null) {
            // Its options go before it does.
            piece = piece.Fitted(place);
            kinds = [];
            if (piece.Problem(place, kinds, []) is not null) return null;
        }
        placed.UnionWith(kinds);
        return piece;
    }

    /// The layout with a new piece of `kind` where it first fits.
    private DeviceLayout Placing(LayoutPieceKind kind) {
        var piece = new LayoutPiece(Guid.NewGuid(), kind, Units: 0, Grows: false);
        var problem = Problem();
        return Places(piece).Select(target => Moving(piece, target, LayoutEditFacts.Designed))
            .FirstOrDefault(candidate => candidate != this && candidate.Problem() != problem) ?? this;
    }

    /// The layout with the window's buttons first on the window's top edge:
    /// at the start of the top bar, or else of the sidebar's first row.
    private DeviceLayout LeadingWithWindowButtons() {
        if (Problem() != LayoutProblem.WindowButtonsPlace
            || Pieces().FirstOrDefault(piece => piece.Kind == LayoutPieceKind.WindowButtons) is not { } buttons) return this;
        var without = Removing(buttons.Id).Layout;
        LayoutEdge[] edges = Region(LayoutEdge.Top).IsOpen ? [LayoutEdge.Top] : [LayoutEdge.Leading, LayoutEdge.Trailing, LayoutEdge.Top];
        return edges.Select(edge => without.Leading(buttons, edge)).FirstOrDefault(candidate => candidate.Problem() is null) ?? this;
    }

    /// The layout with `piece` first in the first row along `edge`, or in a
    /// row of its own there.
    private DeviceLayout Leading(LayoutPiece piece, LayoutEdge edge) => Revising(edge, region => region with {
        Items = region.Items.FirstOrDefault() is LayoutRow row
            ? [row with { Items = [piece, .. row.Items] }, .. region.Items.Skip(1)]
            : [new LayoutRow(Guid.NewGuid(), [piece]), .. region.Items],
        Extent = !edge.IsSide ? Math.Max(1, region.Items.OfType<LayoutRow>().Count())
            : region.Extent > 0 ? region.Extent : LayoutEdge.StandardSideWidth
    });

    #endregion
}
