using CrestCore.Contracts;

namespace CrestCore.Application;

/// A piece of a window's chrome as the layout pass places it: the stored
/// piece with the sizes it may take, how it gives way when its row runs out
/// of room, and where it stands in the slot the pass hands it. Each kind of
/// piece is one subclass, which the piece's role makes, and its settings are
/// the piece's own fields.
internal abstract class LayoutComponent {
    #region Static Variables

    /// How far apart the held buttons of a field stand.
    public const double HeldButtonReach = 26;

    #endregion

    #region Variables

    public LayoutPiece Piece { get; }

    public LayoutPieceKind Kind => Piece.Kind;

    /// How it gives way where its row runs out of room.
    public virtual LayoutSqueeze Squeeze => Kind.OffersMenuRow ? LayoutSqueeze.FoldsIntoMore : LayoutSqueeze.Drops;

    /// Its share of the room left over among the components that grow
    /// beside it.
    public int Weight => Piece.Weight;

    #endregion

    #region Constructors

    protected LayoutComponent(LayoutPiece piece) {
        Piece = piece;
    }

    #endregion

    #region Abstract Methods

    /// Where it stands in `slot` and how.
    public abstract LayoutPlacement Place(LayoutSlot slot);

    #endregion

    #region Actions - Making

    /// The component `piece` is, as its role makes it.
    public static LayoutComponent Of(LayoutPiece piece) => piece.Kind.Role.Component(piece);

    #endregion

    #region Actions - Sizing

    /// Whether it grows into the room its row leaves in `form`.
    public bool Grows(LayoutForm form) => Piece.Grows && (form.Span(Kind)?.Grows ?? false);

    /// The narrowest it stands across a row, before it holds anything.
    public virtual double LeastWidth => Kind.MinimumWidth;

    /// The fewest columns it takes across a row on columns `gap` apart.
    public int LeastColumns(double gap) {
        if (Kind.ControlUnits is { } units) return units;
        var least = Kind.MinimumWidth > 0 ? LayoutGrid.Columns(reaching: LeastWidth, gap) : 0;
        if (Piece.Grows || Kind.Role.IsEmptyRoom) return least;
        return Math.Min(least, Math.Max(1, Piece.Units));
    }

    /// How wide it stands across a row on `grid` when the row has room: its
    /// units, or its least columns where it grows.
    public double FullWidth(LayoutGrid grid) =>
        Kind.ControlUnits is { } units ? grid.Span(units) : grid.Span(Math.Max(LeastColumns(grid.Gap), Piece.Units));

    /// How narrow it may stand across a row on `grid`: as wide as it stands
    /// where it keeps its width, else its least columns.
    public double NarrowestWidth(LayoutGrid grid) =>
        Squeeze.Narrows || Piece.Grows ? grid.Span(LeastColumns(grid.Gap)) : FullWidth(grid);

    /// The piece sized as it starts at `landing`: the size it has kept
    /// where that place allows it, so moving a piece never undoes the size
    /// the person gave it, else the place's standard size. Only down a
    /// side's column does a piece take part of the width.
    public LayoutPiece Landing(LayoutLanding landing, LayoutEditFacts facts) {
        var breadth = landing.InSideColumn && Kind.SideColumns > 0 && Piece.Breadth >= Kind.SideColumns ? Piece.Breadth : 0;
        var along = landing.InRail ? Kind.Rail : Kind.Side;
        if (((landing.InSideColumn ? along : Kind.Bar) ?? Kind.Bar ?? Kind.Side) is not { } span)
            return Piece with { Units = 1, Grows = false, Breadth = 0 };
        if (landing.Cells is { } cells && !span.Grows) {
            var perRow = landing.InSideColumn && !landing.InRail
                ? CellsPerRow(breadth, landing.SideWidth ?? LayoutEdge.StandardSideWidth, facts) : 1;
            var units = (cells + perRow - 1) / perRow;
            return Piece with { Units = Math.Clamp(units, span.Minimum, span.Maximum), Grows = false, Breadth = breadth };
        }
        if (Piece.Grows && span.Grows) return Piece with { Breadth = breadth };
        if (!Piece.Grows && span.Holds(Piece.Units)) return Piece with { Breadth = breadth };
        return Piece with { Units = span.Standard, Grows = span.Grows, Breadth = breadth };
    }

    /// How many cells it holds where it stands in `layout`, for a component
    /// whose size counts them; null for one sized otherwise.
    public virtual int? CellsHeld(DeviceLayout layout, LayoutEditFacts facts) => null;

    /// The piece down a side turned from `oldWidth` wide to `newWidth`,
    /// holding what it held.
    public virtual LayoutPiece Refitted(double oldWidth, double newWidth, LayoutEditFacts facts) => Piece;

    /// How many cells a row holds down a side `sideWidth` wide: one for each
    /// column a piece `breadth` columns wide takes, or each of the side's
    /// when it takes them all.
    protected static int CellsPerRow(int breadth, double sideWidth, LayoutEditFacts facts) =>
        Math.Max(1, breadth > 0 ? breadth : facts.Columns(sideWidth));

    #endregion

    #region Actions - Placing

    /// Its placement at `frame` in `slot`, rounded by `radius`.
    protected LayoutPlacement Placed(LayoutSlot slot, LayoutFrame frame, double radius, LayoutPlacementState? state = null) =>
        new(Piece.Id, Kind, slot.Form, slot.Edge, frame, radius, state ?? LayoutPlacementState.Shown);

    #endregion
}
