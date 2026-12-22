namespace CrestCore.Contracts;

/// Where a piece lands in a layout: down a side's column, into a row, in a
/// new row of a bar, on an edge that is closed, in a corner or on its
/// handle, among the buttons the address field holds, or in the tray, which
/// takes it out. Each target puts a piece in its place itself, so an editor
/// names one and the layout does the rest.
[ContractUnion(HasVisitor = true)]
public abstract record LayoutTarget {
    #region Abstract Methods

    /// The edge the target lies along, or null for the tray, a corner and
    /// the address field.
    internal abstract LayoutEdge? Along { get; }

    /// `layout` with `piece`, which stands nowhere in it, at this target,
    /// sized as it starts here; `cells` is what a piece whose size counts
    /// its cells held where it stood.
    internal abstract DeviceLayout Receiving(LayoutPiece piece, DeviceLayout layout, LayoutEditFacts facts, int? cells);

    #endregion
}

/// Down the side along `Edge`'s column, before the item at `Index`.
public sealed record LayoutColumnTarget(LayoutEdge Edge, int Index) : LayoutTarget {
    #region Variables

    internal override LayoutEdge? Along => Edge;

    #endregion

    #region Actions - Placing

    internal override DeviceLayout Receiving(LayoutPiece piece, DeviceLayout layout, LayoutEditFacts facts, int? cells) {
        var region = layout.Region(Edge);
        var placed = piece.Component.Landing(
            new(InSideColumn: !piece.Kind.IsControl, InRail: region.IsRail, cells, region.Extent), facts);
        LayoutItem item = piece.Kind.IsControl ? new LayoutRow(Guid.NewGuid(), [placed]) : placed;
        return layout.Revising(Edge, region => region with { Items = DeviceLayout.Inserting(region.Items, item, Index) });
    }

    #endregion
}

/// Into the row `RowId` of the edge along `Edge`, before the piece at
/// `Index`.
public sealed record LayoutRowTarget(LayoutEdge Edge, Guid RowId, int Index) : LayoutTarget {
    #region Variables

    internal override LayoutEdge? Along => Edge;

    #endregion

    #region Actions - Placing

    internal override DeviceLayout Receiving(LayoutPiece piece, DeviceLayout layout, LayoutEditFacts facts, int? cells) {
        var region = layout.Region(Edge);
        var placed = piece.Component.Landing(new(InSideColumn: false, InRail: false, cells, region.Extent), facts);
        return layout.Revising(Edge, region => region with {
            Items = [.. region.Items.Select(item => item is LayoutRow row && row.Id == RowId
                ? row with { Items = DeviceLayout.Inserting(row.Items, placed, Index) } : item)],
        });
    }

    #endregion
}

/// A new row of the bar along `Edge`, before the row at `Index`.
public sealed record LayoutNewRowTarget(LayoutEdge Edge, int Index) : LayoutTarget {
    #region Variables

    internal override LayoutEdge? Along => Edge;

    #endregion

    #region Actions - Placing

    internal override DeviceLayout Receiving(LayoutPiece piece, DeviceLayout layout, LayoutEditFacts facts, int? cells) {
        var region = layout.Region(Edge);
        var placed = piece.Component.Landing(new(InSideColumn: false, InRail: false, cells, region.Extent), facts);
        return layout.Revising(Edge, region => {
            var items = DeviceLayout.Inserting(region.Items, new LayoutRow(Guid.NewGuid(), [placed]), Index);
            return region with { Items = items, Extent = items.Count };
        });
    }

    #endregion
}

/// The edge along `Edge` while it is closed, opened to hold the piece: a
/// side at the standard width, the piece alone down it, or a bar one row
/// tall.
public sealed record LayoutOpenEdgeTarget(LayoutEdge Edge) : LayoutTarget {
    #region Variables

    internal override LayoutEdge? Along => Edge;

    #endregion

    #region Actions - Placing

    internal override DeviceLayout Receiving(LayoutPiece piece, DeviceLayout layout, LayoutEditFacts facts, int? cells) {
        var alone = Edge.IsSide && !piece.Kind.IsControl;
        var extent = Edge.IsSide ? LayoutEdge.StandardSideWidth : 1;
        var placed = piece.Component.Landing(new(InSideColumn: alone, InRail: false, cells, extent), facts);
        LayoutItem item = alone ? placed : new LayoutRow(Guid.NewGuid(), [placed]);
        return layout.Revising(Edge, region => region with { Items = [item], Extent = extent });
    }

    #endregion
}

/// The corner `Corner`, made one of its own if it isn't, before the piece
/// at `Index`.
public sealed record LayoutCornerTarget(LayoutCorner Corner, int Index) : LayoutTarget {
    #region Variables

    internal override LayoutEdge? Along => null;

    #endregion

    #region Actions - Placing

    internal override DeviceLayout Receiving(LayoutPiece piece, DeviceLayout layout, LayoutEditFacts facts, int? cells) {
        var placed = piece.Component.Landing(new(InSideColumn: false, InRail: false, cells, SideWidth: null), facts);
        return layout.Giving(Corner, LayoutCornerOwner.Own).Revising(Corner,
            corner => corner with { Items = DeviceLayout.Inserting(corner.Items, placed, Index) });
    }

    #endregion
}

/// The handle of the corner `Corner`: the corner made one of its own, the
/// piece after whatever it holds then, the side's window buttons included
/// where they come with it.
public sealed record LayoutCornerHandleTarget(LayoutCorner Corner) : LayoutTarget {
    #region Variables

    internal override LayoutEdge? Along => null;

    #endregion

    #region Actions - Placing

    internal override DeviceLayout Receiving(LayoutPiece piece, DeviceLayout layout, LayoutEditFacts facts, int? cells) {
        var own = layout.Giving(Corner, LayoutCornerOwner.Own);
        return new LayoutCornerTarget(Corner, own.Corner(Corner).Items.Count).Receiving(piece, own, facts, cells);
    }

    #endregion
}

/// Among the buttons the address field `FieldId` holds: at its start, before
/// the lock, when `Leads`, or else at its end, before the button at `Index`
/// of those already at that end. The button keeps its room there. The
/// layout an edit is made to names each field's buttons, so the field keeps
/// the others.
public sealed record LayoutFieldTarget(Guid FieldId, bool Leads, int Index) : LayoutTarget {
    #region Variables

    internal override LayoutEdge? Along => null;

    #endregion

    #region Actions - Placing

    internal override DeviceLayout Receiving(LayoutPiece piece, DeviceLayout layout, LayoutEditFacts facts, int? cells) {
        if (layout.Pieces().FirstOrDefault(placed => placed.Id == FieldId) is not { } field) return layout;
        return layout.Resizing(field.Component.Holding(new LayoutHeldButton(piece.Id, piece.Kind, Leads, ShowsOnHover: false), Index));
    }

    #endregion
}

/// The tray, which takes the piece out of the layout.
public sealed record LayoutTrayTarget : LayoutTarget {
    #region Variables

    internal override LayoutEdge? Along => null;

    #endregion

    #region Actions - Placing

    internal override DeviceLayout Receiving(LayoutPiece piece, DeviceLayout layout, LayoutEditFacts facts, int? cells) => layout;

    #endregion
}
