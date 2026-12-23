namespace CrestCore.Contracts;

/// How the pinned extensions stand on their piece's cells: the first `Shown`
/// of the Space's pins, a cell each, with a button for the rest in the cell
/// after them where the piece is too small for all, and the `Cells` the
/// piece takes, those it keeps empty included.
public sealed record LayoutPinnedCells(int Shown, int Cells);
