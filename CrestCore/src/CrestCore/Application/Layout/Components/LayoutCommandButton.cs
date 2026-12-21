using CrestCore.Contracts;

namespace CrestCore.Application;

/// A button that runs its kind's command: a cell a unit tall in the middle
/// of its row, which folds into the row's More menu where its command works
/// from a menu.
internal sealed class LayoutCommandButton(LayoutPiece piece) : LayoutComponent(piece) {
    #region Actions - Standing Down a Side

    /// A cell tall, as a button is.
    protected override double StandingHeight(bool inRail, int columns, LayoutColumnFacts facts) => LayoutPieceKind.UnitPoints;

    public override double LeastColumnHeight(double height, bool inRail, double tabRowPitch) => height;

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Given.CenteredDown(LayoutPieceKind.UnitPoints), radius: slot.ChipRadius);

    #endregion
}
