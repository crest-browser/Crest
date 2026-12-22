using CrestCore.Application;

namespace CrestCore.Contracts;

/// How wide each of `Pieces` stands across a row on `Grid`, as an editor
/// draws them, their cells in `Lines` of a bar's rows, where a Space has
/// `PinCount` pinned tabs and `ExtensionPins` pinned extensions.
public sealed record MeasureAcross(IReadOnlyList<LayoutPiece> Pieces, LayoutGridFacts Grid, int Lines, int PinCount,
    int ExtensionPins) : Query<LayoutAcrossMeasures> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override LayoutAcrossMeasures Answer(CrestApp app) =>
        new([.. Pieces.Select(piece => piece.Component.AcrossMeasure(Grid, Lines, PinCount, ExtensionPins))]);

    #endregion
}
