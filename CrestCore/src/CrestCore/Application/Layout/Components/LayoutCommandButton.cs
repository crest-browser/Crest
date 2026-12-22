using CrestCore.Contracts;

namespace CrestCore.Application;

/// A button that runs its kind's command: a cell a unit tall in the middle
/// of its row, which folds into the row's More menu where its command works
/// from a menu.
internal sealed class LayoutCommandButton(LayoutPiece piece) : LayoutComponent(piece);
