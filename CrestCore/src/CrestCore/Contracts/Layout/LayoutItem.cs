using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// Where an item stands while the layout is checked: its edge, whether it
/// stands alone in a side's column (rather than in a bar or a row), and
/// whether that side draws as a rail.
internal sealed record LayoutPlace(LayoutEdge Edge, bool InSideColumn, bool InRail, bool InRow);

/// A button the address field holds at one of its ends: at its start, before
/// the lock, when it `Leads`, or else at its end, after the address. One that
/// `ShowsOnHover` floats over the address while the pointer is over the
/// field, as a tab's close button floats over its title; any other keeps its
/// room at the field's edge.
public sealed record LayoutHeldButton(Guid Id, LayoutPieceKind Kind, bool Leads, bool ShowsOnHover);

#endregion

/// One thing a region holds: a piece, a button row of pieces, or an item a
/// later build added that this build keeps without reading. Each platform
/// draws every case through its visitor, so a case added here fails to compile
/// until each platform draws it.
[ContractUnion(HasVisitor = true)]
public abstract record LayoutItem(Guid Id) {
    #region Abstract Methods

    /// The first rule this item breaks standing at `place`, counting every
    /// piece it holds into `kinds` and every identity into `identities`, or
    /// null when it breaks none.
    internal abstract LayoutProblem? Problem(LayoutPlace place, List<LayoutPieceKind> kinds, HashSet<Guid> identities);

    /// This item without the rows it holds that hold nothing, or null when it
    /// is itself such a row. A conditional piece or a kept item is something.
    internal abstract LayoutItem? Pruned();

    /// Every piece this item is or holds, in order.
    internal abstract IEnumerable<LayoutPiece> Pieces();

    /// This item, and every item it holds, with the identities `identities`
    /// hands on from the layout it replaces.
    internal abstract LayoutItem Identified(LayoutIdentities identities);

    #endregion

    #region Actions - Contents

    /// This item and every item it holds, in order.
    internal virtual IEnumerable<LayoutItem> Descendants() => [this];

    #endregion
}

/// A placed piece: its kind, the units it takes along its region, and whether
/// it grows into the room its region has left, ignoring `Units`. Down a wide
/// side, `Breadth` is how many of the side's columns it takes across, so
/// pieces narrower than the side stand beside one another, or zero for the
/// width it is left; along a bar, it is the rows it takes down, zero for its
/// own row or both rows of a two-row bar for a piece with that form; `Weight` is its share of the room beside the other
/// pieces that grow with it. `Holds` is the buttons a piece that holds them
/// carries, the address field's, in order; null leaves it today's: the Site
/// Controls at its end, unless they stand on their own. `Lead` is how many
/// of a wide side's columns it leaves empty before it in its line, so it
/// keeps the place it was sized to.
public sealed record LayoutPiece(Guid Id, LayoutPieceKind Kind, int Units, bool Grows, int Breadth = 0, int Weight = 1,
    IReadOnlyList<LayoutHeldButton>? Holds = null, int Lead = 0) : LayoutItem(Id) {
    #region Static Variables

    /// The most units any piece is held to, whatever its kind.
    internal const int MaximumUnits = 64;

    /// The most of a side's columns any piece takes across.
    internal const int MaximumBreadth = 12;

    /// The largest share a growing piece takes beside one taking the least:
    /// three to one, three quarters of their room.
    internal const int MaximumWeight = 3;

    /// The most buttons one piece holds.
    internal const int MaximumHeld = 6;

    #endregion

    #region Actions - Checking

    internal override LayoutProblem? Problem(LayoutPlace place, List<LayoutPieceKind> kinds, HashSet<Guid> identities) {
        if (!identities.Add(Id)) return LayoutProblem.RepeatedIdentity;
        kinds.Add(Kind);
        if (HeldProblem(place, kinds, identities) is { } held) return held;
        if (Units is < 1 or > MaximumUnits) return LayoutProblem.SizeOutOfRange;
        if (Weight is < 1 or > MaximumWeight) return LayoutProblem.SizeOutOfRange;
        if (Breadth != 0 && !BreadthFits(place)) return LayoutProblem.SizeOutOfRange;
        if (Lead != 0 && !LeadFits(place)) return LayoutProblem.SizeOutOfRange;
        if (place.InRail && !Kind.HasRailForm) return LayoutProblem.NoForm;
        if (Kind.IsControl) return place.InSideColumn ? LayoutProblem.ControlOutsideRow : Grows ? LayoutProblem.SizeOutOfRange : null;
        var span = !place.InSideColumn ? Kind.Bar : place.InRail ? Kind.Rail : Kind.Side;
        if (span is null) return place.InSideColumn ? LayoutProblem.ControlOutsideRow : LayoutProblem.NoForm;
        return (Grows ? span.Grows : span.Holds(Units)) ? null : LayoutProblem.SizeOutOfRange;
    }

    /// Whether the piece's `Breadth` fits where it stands: as many of a
    /// side's columns as it narrows to or more, or both rows of a bar.
    private bool BreadthFits(LayoutPlace place) {
        if (place.InSideColumn) return Kind.SideColumns > 0 && Breadth >= Kind.SideColumns && Breadth <= MaximumBreadth;
        return place.InRow && !place.Edge.IsSide && Kind.SpansBarRows && Breadth == LayoutEdge.MaximumBarRows;
    }

    /// Whether the piece's `Lead` fits where it stands: down a wide side's
    /// column, fewer columns than a side has.
    private bool LeadFits(LayoutPlace place) =>
        place.InSideColumn && Kind.SideColumns > 0 && Lead is > 0 and < MaximumBreadth;

    /// The first rule the buttons this piece holds break, counting each
    /// into `identities`, and into `kinds` where it shows them: only a piece
    /// that holds buttons holds any, no more than `MaximumHeld`, each a
    /// one-cell button. Down a rail the field is a button that shows none.
    private LayoutProblem? HeldProblem(LayoutPlace place, List<LayoutPieceKind> kinds, HashSet<Guid> identities) {
        if (Holds is not { Count: > 0 } holds) return null;
        if (!Kind.HoldsButtons) return LayoutProblem.NoForm;
        if (holds.Count > MaximumHeld) return LayoutProblem.TooManyPieces;
        foreach (var held in holds) {
            if (!identities.Add(held.Id)) return LayoutProblem.RepeatedIdentity;
            if (!held.Kind.FitsInField) return LayoutProblem.NoForm;
            if (!place.InRail) kinds.Add(held.Kind);
        }
        return null;
    }

    internal override LayoutItem Pruned() => this;

    internal override IEnumerable<LayoutPiece> Pieces() => [this];

    /// The component this piece is, as its role makes it.
    internal LayoutComponent Component => LayoutComponent.Of(this);

    internal override LayoutItem Identified(LayoutIdentities identities) => this with { Id = identities.Piece(this) };

    #endregion

    #region Actions - Equality

    public bool Equals(LayoutPiece? other) =>
        other is not null && Id == other.Id && Kind == other.Kind && Units == other.Units && Grows == other.Grows
        && Breadth == other.Breadth && Weight == other.Weight && (Holds is null) == (other.Holds is null)
        && (Holds is null || Holds.SequenceEqual(other.Holds!));

    public override int GetHashCode() => HashCode.Combine(Id, Kind, Units, Grows, Breadth, Weight, Holds?.Count ?? -1);

    #endregion
}

/// A row of pieces across a side, as a bar holds: a button row. A bar's own
/// rows are rows too. A row holds pieces and kept items, never other rows.
public sealed record LayoutRow(Guid Id, IReadOnlyList<LayoutItem> Items) : LayoutItem(Id) {
    #region Static Variables

    /// The most items one row holds.
    internal const int MaximumItems = 12;

    #endregion

    #region Actions - Checking

    internal override LayoutProblem? Problem(LayoutPlace place, List<LayoutPieceKind> kinds, HashSet<Guid> identities) {
        if (place.InRow) return LayoutProblem.NestedRow;
        if (!identities.Add(Id)) return LayoutProblem.RepeatedIdentity;
        if (Items.Count > MaximumItems) return LayoutProblem.TooManyPieces;
        var inside = place with { InSideColumn = false, InRow = true };
        foreach (var item in Items)
            if (item.Problem(inside, kinds, identities) is { } problem) return problem;
        return null;
    }

    internal override LayoutItem? Pruned() => Items.Count == 0 ? null : this;

    internal override IEnumerable<LayoutPiece> Pieces() => Items.SelectMany(item => item.Pieces());

    internal override LayoutItem Identified(LayoutIdentities identities) {
        var row = this with { Items = [.. Items.Select(item => item.Identified(identities))] };
        return row with { Id = identities.Row(row) };
    }

    #endregion

    #region Actions - Contents

    internal override IEnumerable<LayoutItem> Descendants() => [this, .. Items.SelectMany(item => item.Descendants())];

    #endregion

    #region Actions - Equality

    public bool Equals(LayoutRow? other) => other is not null && Id == other.Id && Items.SequenceEqual(other.Items);

    public override int GetHashCode() => HashCode.Combine(Id, Items.Count);

    #endregion
}

/// An item a later build added, which this build keeps where it stands
/// without reading it. The device store holds what it is, so a layout this
/// build saves gives it back.
public sealed record LayoutKeptItem(Guid Id) : LayoutItem(Id) {
    #region Actions - Checking

    internal override LayoutProblem? Problem(LayoutPlace place, List<LayoutPieceKind> kinds, HashSet<Guid> identities) =>
        identities.Add(Id) ? null : LayoutProblem.RepeatedIdentity;

    internal override LayoutItem Pruned() => this;

    internal override IEnumerable<LayoutPiece> Pieces() => [];

    internal override LayoutItem Identified(LayoutIdentities identities) => this;

    #endregion
}
