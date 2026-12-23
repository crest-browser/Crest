using CrestCore.Contracts;

namespace CrestCore.Application;

/// A button that runs its piece's command: a cell a unit tall in the middle
/// of its row, which folds into the row's More menu in its command's order,
/// where its command works from a menu. One whose command a later build added
/// keeps its cell and offers nothing.
internal sealed class LayoutCommandButton(LayoutPiece piece) : LayoutComponent(piece) {
    #region Variables

    private CommandButton? Button => Piece.Actions?.Cells.FirstOrDefault()?.Command?.Button;

    public override int FoldPriority => Button?.FoldPriority ?? Kind.FoldPriority;

    public override bool OffersMenuRow => Button?.View.WorksFromMenu == true;

    public override bool KeepsWindowCorner => Button?.KeepsWindowCorner == true;

    #endregion
}
