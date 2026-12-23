using CrestCore.Application;

namespace CrestCore.Contracts;

/// How many columns `Piece` takes across a row where it is a button, or a
/// piece that holds a few of them, and 0 for one sized in units. An editor
/// measures a button's columns from the cell it draws it in, so it needs no
/// app.
public sealed record CountControlColumns(LayoutPiece Piece) : StandaloneQuery<int> {
    #region Actions - Answering

    internal override int Answer(StandaloneContext context) => Piece.Component.ControlUnits ?? 0;

    #endregion
}
