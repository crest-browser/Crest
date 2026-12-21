using CrestCore.Contracts;

namespace CrestCore.Application;

/// The Space's pinned tabs as tiles, which slide with their Space and fold
/// into the row's More menu where the row runs out of room.
internal sealed class LayoutPinnedTabs(LayoutPiece piece) : LayoutComponent(piece) {
    #region Actions - Sizing

    /// The pins it holds, kept as its side turns from a wide side to a
    /// rail or back: each row of their grid across a wide side is a row's
    /// tiles down a rail, and back.
    public override LayoutPiece Refitted(double oldWidth, double newWidth, LayoutEditFacts facts) {
        var (wasRail, isRail) = (LayoutEdge.IsRailWidth(oldWidth), LayoutEdge.IsRailWidth(newWidth));
        if (oldWidth <= 0 || newWidth <= 0 || wasRail == isRail || (isRail ? Kind.Rail : Kind.Side) is not { } span) return Piece;
        var perRow = facts.PinRows.PerRow(isRail ? oldWidth : newWidth);
        var held = isRail ? Piece.Units * perRow : (Piece.Units + perRow - 1) / perRow;
        return Piece with { Units = Math.Clamp(held, span.Minimum, span.Maximum) };
    }

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Form.IsAcross ? slot.Given.CenteredDown(LayoutPieceKind.FieldPoints) : slot.Given,
            radius: slot.ChipRadius);

    #endregion
}
