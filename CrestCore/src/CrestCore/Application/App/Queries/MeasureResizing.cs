using CrestCore.Application;

namespace CrestCore.Contracts;

/// How `Piece` sizes where `Facts` say it stands: the units it may take, the
/// steps its grabber snaps to, and the columns it may take across a wide
/// side. Nothing changes, so an editor asks as it places each piece.
public sealed record MeasureResizing(LayoutPiece Piece, LayoutResizeFacts Facts) : Query<LayoutResizing> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override LayoutResizing Answer(CrestApp app) => Piece.Component.Resizing(Facts);

    #endregion
}
