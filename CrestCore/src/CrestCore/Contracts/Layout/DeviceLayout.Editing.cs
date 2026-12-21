using CrestCore.Application;

namespace CrestCore.Contracts;

/// The changes an editor makes to a layout, each a whole new candidate the
/// device then checks. Nothing here decides what a layout may hold; the
/// checks do.
public sealed partial record DeviceLayout {
    #region Actions - Revising

    /// The layout with the region along `edge` as `revise` makes it.
    internal DeviceLayout Revising(LayoutEdge edge, Func<LayoutRegion, LayoutRegion> revise) =>
        this with { Regions = [.. Regions.Select(region => region.Edge == edge ? revise(region) : region)] };

    /// The layout with the corner `corner` as `revise` makes it.
    internal DeviceLayout Revising(LayoutCorner corner, Func<LayoutCornerRegion, LayoutCornerRegion> revise) =>
        this with { Corners = [.. Corners.Select(held => held.Corner == corner ? revise(held) : held)] };

    /// `items` with `item` before the one at `index`, held to their ends.
    internal static IReadOnlyList<LayoutItem> Inserting(IReadOnlyList<LayoutItem> items, LayoutItem item, int index) {
        var list = items.ToList();
        list.Insert(Math.Clamp(index, 0, list.Count), item);
        return list;
    }

    #endregion

    #region Actions - Moving

    /// The layout with `piece` taken from wherever it stands and put at
    /// `target`, sized as it starts there: the piece as the layout holds
    /// it, where it holds one, so a move changes nothing else of it.
    internal DeviceLayout Moving(LayoutPiece piece, LayoutTarget target, LayoutEditFacts facts) {
        var own = Pieces().FirstOrDefault(placed => placed.Id == piece.Id) ?? piece;
        var cells = own.Component.CellsHeld(this, facts);
        return target.Receiving(own, Removing(piece.Id).Layout, facts, cells);
    }

    /// The layout without the piece `id`, and the piece it took: one the
    /// address field holds comes out of the field.
    internal (DeviceLayout Layout, LayoutPiece? Piece) Removing(Guid id) {
        if (Holder(id) is var (field, held)) {
            var piece = new LayoutPiece(held.Id, held.Kind, Units: 1, Grows: false);
            return (Resizing(field with { Holds = [.. field.Holds!.Where(button => button.Id != id)] }), piece);
        }
        var taken = Pieces().FirstOrDefault(piece => piece.Id == id);
        IReadOnlyList<LayoutItem> Without(IReadOnlyList<LayoutItem> items) => [
            .. items.Where(item => item is not LayoutPiece { } piece || piece.Id != id)
                .Select(item => item is LayoutRow row ? row with { Items = Without(row.Items) } : item),
        ];
        var layout = this with {
            Corners = [.. Corners.Select(corner => corner with { Items = Without(corner.Items) })],
            Regions = [.. Regions.Select(region => region with { Items = Without(region.Items) })],
        };
        return (layout, taken);
    }

    /// The layout without the piece or held button `id`. The last Site
    /// Controls standing on their own go to the end of an address field
    /// that shows a site's requests, as today's field holds them, so a
    /// page's prompts keep a place to ask.
    internal DeviceLayout Without(Guid id) {
        var standsAlone = Holder(id) is null;
        var (layout, taken) = Removing(id);
        if (!standsAlone || taken?.Kind != LayoutPieceKind.SiteControls || layout.Problem() != LayoutProblem.MissingSiteRoute)
            return layout;
        var shown = layout.Regions.Where(region => !region.IsRail).SelectMany(region => region.Items)
            .Concat(layout.Corners.SelectMany(corner => corner.Items));
        var field = shown.SelectMany(item => item.Pieces())
            .FirstOrDefault(piece => piece.Kind.HoldsButtons && piece.Holds is { } holds && holds.Count < piece.Kind.MostHeld);
        if (field is null) return layout;
        LayoutHeldButton held = new(taken.Id, LayoutPieceKind.SiteControls, Leads: false, ShowsOnHover: false);
        return layout.Resizing(field with { Holds = [.. field.Holds!, held] });
    }

    /// The field that names `id` among the buttons it holds, and that button.
    internal (LayoutPiece Field, LayoutHeldButton Held)? Holder(Guid id) {
        foreach (var piece in Pieces())
            if (piece.Holds?.FirstOrDefault(held => held.Id == id) is { } held)
                return (piece, held);
        return null;
    }

    /// The places a new piece is tried, in order: the end of the top bar's
    /// last row, the sidebar's first row and column, then every other edge.
    internal IEnumerable<LayoutTarget> Places(LayoutPiece piece) {
        foreach (var edge in new[] { LayoutEdge.Top, LayoutEdge.Leading, LayoutEdge.Trailing, LayoutEdge.Bottom }) {
            if (Regions.FirstOrDefault(region => region.Edge == edge) is not { } region) continue;
            if (region.Extent <= 0) {
                yield return new LayoutOpenEdgeTarget(edge);
                continue;
            }
            var rows = region.Items.OfType<LayoutRow>().ToList();
            if (rows.LastOrDefault() is { } last) yield return new LayoutRowTarget(edge, last.Id, last.Items.Count);
            if (edge.IsSide && rows.FirstOrDefault() is { } first) yield return new LayoutRowTarget(edge, first.Id, first.Items.Count);
            if (edge.IsSide) yield return new LayoutColumnTarget(edge, region.Items.Count);
            if (!edge.IsSide && rows.Count < LayoutEdge.MaximumBarRows) yield return new LayoutNewRowTarget(edge, region.Items.Count);
        }
    }

    #endregion

    #region Actions - Corners

    /// The layout with `corner` given to `owner`. What a corner of its own
    /// held goes to whichever of its side and its bar now holds the corner,
    /// at the corner's end. The window's buttons, which stand first on the
    /// window's top edge, go with the top corner: into a corner of its own,
    /// or to the start of the bar that runs across it.
    internal DeviceLayout Giving(LayoutCorner corner, LayoutCornerOwner owner) {
        var held = Corner(corner);
        if (held.Owner == owner) return this;
        var layout = this;
        var kept = held.Items.ToList();
        List<LayoutItem> released = [];
        if (!owner.HoldsPieces) {
            released = kept;
            kept = [];
        }
        // The side's window buttons stand below a corner the side gives away.
        if (corner.Bar == LayoutEdge.Top && owner.TakesFromSide && SideWindowButtons(corner.Side) is { } buttons) {
            layout = layout.Removing(buttons.Id).Layout;
            if (owner.HoldsPieces) kept.Insert(0, buttons);
            else layout = layout.InsertingIntoBar([buttons], corner.Bar, atStart: true);
        }
        layout = layout with {
            Corners = [.. layout.Corners.Where(other => other.Corner != corner), new LayoutCornerRegion(corner, owner, kept)],
        };
        if (released.Count == 0) return layout;
        return owner == LayoutCornerOwner.Bar
            ? layout.InsertingIntoBar(released, corner.Bar, atStart: corner.Side == LayoutEdge.Leading)
            : layout.InsertingIntoSide(released, corner.Side, atTop: corner.Bar == LayoutEdge.Top);
    }

    /// The window's buttons, where they stand first in the side along
    /// `edge`.
    private LayoutPiece? SideWindowButtons(LayoutEdge edge) {
        var region = Region(edge);
        if (region.Extent <= 0) return null;
        return region.Items.FirstOrDefault() is LayoutRow { Items: [LayoutPiece { Kind: var kind } piece, ..] }
            && kind == LayoutPieceKind.WindowButtons ? piece : null;
    }

    /// The layout with `items` in the bar along `edge`'s row nearest the
    /// window's edge, at its start or its end, or in a new row of its own.
    /// The window's buttons stand first in whichever row they join.
    private DeviceLayout InsertingIntoBar(IReadOnlyList<LayoutItem> items, LayoutEdge edge, bool atStart) =>
        Revising(edge, region => {
            var rows = region.Items.Select((item, index) => (item, index)).Where(entry => entry.item is LayoutRow).ToList();
            if (rows.Count == 0) {
                var added = Inserting(region.Items, new LayoutRow(Guid.NewGuid(), items), edge == LayoutEdge.Top ? 0 : region.Items.Count);
                return region with { Items = added, Extent = added.Count };
            }
            var (found, at) = edge == LayoutEdge.Top ? rows[0] : rows[^1];
            var row = (LayoutRow)found;
            List<LayoutItem> all = atStart ? [.. items, .. row.Items] : [.. row.Items, .. items];
            var joined = all.Where(IsWindowButtons).Concat(all.Where(item => !IsWindowButtons(item))).ToList();
            var regionItems = region.Items.ToList();
            regionItems[at] = row with { Items = joined };
            return region with { Items = regionItems };
        });

    /// The layout with `items` at the start of the side along `edge`'s row
    /// nearest the corner, or in a new row there.
    private DeviceLayout InsertingIntoSide(IReadOnlyList<LayoutItem> items, LayoutEdge edge, bool atTop) =>
        Revising(edge, region => {
            var index = atTop ? 0 : region.Items.Count - 1;
            var regionItems = region.Items.ToList();
            if (index >= 0 && index < regionItems.Count && regionItems[index] is LayoutRow row) {
                regionItems[index] = row with { Items = [.. items, .. row.Items] };
            } else {
                regionItems.Insert(atTop ? 0 : regionItems.Count, new LayoutRow(Guid.NewGuid(), items));
            }
            return region with { Items = regionItems };
        });

    private static bool IsWindowButtons(LayoutItem item) => item is LayoutPiece { Kind: var kind } && kind == LayoutPieceKind.WindowButtons;

    #endregion

    #region Actions - Sizing

    /// The layout with `piece` sized as it now is, where it stood.
    internal DeviceLayout Resizing(LayoutPiece piece) {
        IReadOnlyList<LayoutItem> Resized(IReadOnlyList<LayoutItem> items) => [
            .. items.Select(item => item switch {
                LayoutPiece was when was.Id == piece.Id => piece,
                LayoutRow row => row with { Items = Resized(row.Items) },
                _ => item,
            }),
        ];
        return this with {
            Regions = [.. Regions.Select(region => region with { Items = Resized(region.Items) })],
            Corners = [.. Corners.Select(corner => corner with { Items = Resized(corner.Items) })],
        };
    }

    /// The layout with the piece `id` sized where it stands: `units` along
    /// its run, growing when `grows`, and down a wide side over `breadth` of
    /// its columns after `lead` it leaves empty, a breadth that reaches the
    /// side's end taking the width it is left.
    internal DeviceLayout Sizing(Guid id, int units, bool grows, int breadth, int lead, LayoutEditFacts facts) {
        if (Pieces().FirstOrDefault(piece => piece.Id == id) is not { } piece) return this;
        // A piece that stops growing gives up its share of the room.
        var sized = piece with { Units = units, Grows = grows, Breadth = breadth, Lead = lead, Weight = grows ? piece.Weight : 1 };
        var layout = Resizing(sized);
        return breadth > 0 && layout.ReachesSideEnd(id, facts) ? layout.Resizing(sized with { Breadth = 0 }) : layout;
    }

    /// Whether the piece `id`, standing down a wide side, reaches the
    /// side's last column.
    private bool ReachesSideEnd(Guid id, LayoutEditFacts facts) {
        if (Regions.FirstOrDefault(region => region.Edge.IsSide && !region.IsRail && region.Items.Any(item => item.Id == id)) is not { } side)
            return false;
        var columns = facts.Columns(side.Extent);
        var place = new LayoutSideColumn(side.Items, columns, inRail: false).Lines().Lines
            .SelectMany(line => line.Places).FirstOrDefault(place => place.ItemId == id);
        return place is not null && place.First + place.Columns >= columns;
    }

    /// The layout with the piece `id` taking `weight` of the room it grows
    /// into beside the others that grow with it.
    internal DeviceLayout Weighing(Guid id, int weight) =>
        Pieces().FirstOrDefault(piece => piece.Id == id) is { } piece ? Resizing(piece with { Weight = weight }) : this;

    /// The layout with the button `id` an address field holds at the
    /// field's start when `leads`, or else at its end, floating over the
    /// address when `showsOnHover`. One moved to the field's other end goes
    /// nearest the address: after the last at its start, or before the
    /// first at its end.
    internal DeviceLayout SettingHeld(Guid id, bool leads, bool showsOnHover) {
        if (Holder(id) is not var (field, held)) return this;
        var set = held with { Leads = leads, ShowsOnHover = showsOnHover };
        if (held.Leads == leads) return Resizing(field with { Holds = [.. field.Holds!.Select(button => button.Id == id ? set : button)] });
        var holds = field.Holds!.Where(button => button.Id != id).ToList();
        var trailing = holds.FindIndex(button => !button.Leads);
        holds.Insert(leads ? holds.FindLastIndex(button => button.Leads) + 1 : trailing >= 0 ? trailing : holds.Count, set);
        return Resizing(field with { Holds = holds });
    }

    /// The layout with the edge along `edge`, closed, opened `extent` deep:
    /// a side `extent` wide, or a bar one row tall, holding nothing yet.
    internal DeviceLayout Opening(LayoutEdge edge, double extent) =>
        Revising(edge, region => region.Items.Count > 0 ? region : region with {
            Items = edge.IsSide ? [] : [new LayoutRow(Guid.NewGuid(), [])],
            Extent = edge.IsSide ? extent : 1,
        });

    /// The layout turned round: each side on the window's other side, its
    /// corners with it.
    internal DeviceLayout Mirrored() => this with {
        Regions = [.. Regions.Select(region => region with { Edge = region.Edge.Across })],
        Corners = [.. Corners.Select(held => held with { Corner = held.Corner.Across })],
    };

    /// The layout with the side along `edge` `extent` wide: turned from a
    /// wide side to a rail or back, each piece keeps what it holds.
    internal DeviceLayout SettingWidth(LayoutEdge edge, double extent, LayoutEditFacts facts) =>
        Revising(edge, region => region with {
            Items = [.. region.Items.Select(item => item is LayoutPiece piece ? piece.Component.Refitted(region.Extent, extent, facts) : item)],
            Extent = extent,
        });

    /// The layout with the bar along `edge` `rows` rows tall, or closed at
    /// none: each new last row holding nothing yet, and only rows of nothing
    /// or Flexible Spaces going, the last first, so the bar keeps a row for
    /// each that holds anything else.
    internal DeviceLayout SettingRows(LayoutEdge edge, int rows) {
        if (edge.IsSide) return this;
        return Revising(edge, region => {
            var kept = region.Items.OfType<LayoutRow>().ToList();
            var count = Math.Min(Math.Max(rows, kept.Count(HoldsPieces)), LayoutEdge.MaximumBarRows);
            if (kept.Count == count) return region;
            while (kept.Count < count) kept.Add(new LayoutRow(Guid.NewGuid(), []));
            while (kept.Count > count) {
                var room = kept.FindLastIndex(row => !HoldsPieces(row));
                if (room < 0) break;
                kept.RemoveAt(room);
            }
            return region with { Items = kept, Extent = kept.Count };
        });
    }

    /// The layout with the piece `id` in a two-row bar taking both its rows,
    /// or its own row again. Taking both, it moves to the nearer end of the
    /// bar's first row, beside the others that do there, as the bar draws
    /// them; a row it leaves empty stays, as room to drop pieces in.
    internal DeviceLayout SpanningRows(Guid id, bool spans) => this with {
        Regions = [.. Regions.Select(region => region.Edge.IsSide ? region : SpanningRows(region, id, spans))],
    };

    private static LayoutRegion SpanningRows(LayoutRegion region, Guid id, bool spans) {
        var rows = region.Items.OfType<LayoutRow>().ToList();
        var items = rows.Select(row => row.Items.ToList()).ToList();
        if (rows.Count != LayoutEdge.MaximumBarRows) return region;
        var held = items.FindIndex(row => row.Any(item => item is LayoutPiece piece && piece.Id == id));
        if (held < 0) return region;
        var index = items[held].FindIndex(item => item is LayoutPiece piece && piece.Id == id);
        var piece = (LayoutPiece)items[held][index];
        var sized = piece with { Breadth = spans ? LayoutEdge.MaximumBarRows : 0 };
        if (spans) {
            var towardStart = index * 2 < items[held].Count - 1;
            items[held].RemoveAt(index);
            static bool Spanning(LayoutItem item) =>
                item is LayoutPiece spanning && spanning.Kind.SpansBarRows && spanning.Breadth == LayoutEdge.MaximumBarRows;
            var first = items[0];
            // The window's buttons keep the first row's start.
            var at = towardStart && !StartsWithWindowButtons(region.Items)
                ? first.TakeWhile(Spanning).Count()
                : first.Count - Enumerable.Reverse(first).TakeWhile(Spanning).Count();
            items[0].Insert(at, sized);
        } else {
            items[held][index] = sized;
        }
        return region with { Items = [.. rows.Zip(items, (row, kept) => row with { Items = kept })] };
    }

    /// Whether `items` start with the window's buttons, first in their first
    /// row.
    private static bool StartsWithWindowButtons(IReadOnlyList<LayoutItem> items) =>
        items.FirstOrDefault() is LayoutRow { Items: [var lead, ..] } && lead.Pieces().FirstOrDefault()?.Kind == LayoutPieceKind.WindowButtons;

    /// Whether `row` holds more than Flexible Spaces.
    private static bool HoldsPieces(LayoutRow row) => row.Items.Any(item => item is LayoutPiece piece && !piece.Kind.Role.IsEmptyRoom);

    #endregion
}
