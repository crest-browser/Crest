using CrestCore.Contracts;

namespace CrestCore.Application;

/// How a component gives way where its row runs out of room: empty room
/// goes first, then pieces fold into the row's More menu in their kind's
/// order, and what scrolls narrows toward its least width. Each member says
/// what it does, so the pass never asks which one it has.
internal sealed class LayoutSqueeze {
    #region Static Variables

    /// Stays whole and in view whatever room is left.
    public static readonly LayoutSqueeze Keeps = new(vanishesFirst: false, folds: false, offersMenuRow: false, narrows: false);

    /// Empty room, which a row gives up before anything else.
    public static readonly LayoutSqueeze Vanishes = new(vanishesFirst: true, folds: false, offersMenuRow: false, narrows: false);

    /// Folds into the row's More menu, where it is offered as a row.
    public static readonly LayoutSqueeze FoldsIntoMore = new(vanishesFirst: false, folds: true, offersMenuRow: true, narrows: false);

    /// Leaves the row with nothing in its place, as a piece with no menu row
    /// does.
    public static readonly LayoutSqueeze Drops = new(vanishesFirst: false, folds: true, offersMenuRow: false, narrows: false);

    /// Narrows toward its least width and scrolls what no longer fits.
    public static readonly LayoutSqueeze Scrolls = new(vanishesFirst: false, folds: true, offersMenuRow: false, narrows: true);

    #endregion

    #region Variables

    /// Whether the row gives it up before anything else.
    public bool VanishesFirst { get; }

    /// Whether the row may fold it away once empty room is gone.
    public bool Folds { get; }

    /// Whether, folded, it stands in the row's More menu.
    public bool OffersMenuRow { get; }

    /// Whether it narrows toward its least width before it folds.
    public bool Narrows { get; }

    #endregion

    #region Constructors

    private LayoutSqueeze(bool vanishesFirst, bool folds, bool offersMenuRow, bool narrows) {
        VanishesFirst = vanishesFirst;
        Folds = folds;
        OffersMenuRow = offersMenuRow;
        Narrows = narrows;
    }

    #endregion
}
