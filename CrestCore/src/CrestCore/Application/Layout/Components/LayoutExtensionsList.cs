using CrestCore.Contracts;

namespace CrestCore.Application;

/// The Extensions button's list: the button's own plate grown into every
/// extension the shown Space has.
///
/// In a side its header is the button's own row, over a hairline, and its
/// rows grow from there toward the free room. Down a rail it opens beside
/// the rail, its header level with the button. Dropped from a bar or the
/// address field it has no header, and stands just clear of the button. Its
/// rows show as many as its room holds, at least `LeastRows`, and the rest
/// scroll.
internal sealed class LayoutExtensionsList(LayoutButtonListFacts facts, double contentHeight) : LayoutButtonList(facts) {
    #region Static Variables

    /// How tall one of the list's rows stands, which its room is measured by.
    private const double RowHeight = 40;

    /// The fewest rows the list shows before the rest scroll, and how many it
    /// shows under a bar, which keeps no room of its own for them: a half row
    /// more than ten, so a longer list shows it scrolls.
    private const int LeastRows = 3;
    private const double BarRows = 10.5;

    /// The line between the header and the rows.
    private const double Hairline = 1;

    /// The room between a bar's button and the list that drops from it.
    private const double DropGap = 6;

    #endregion

    #region Variables

    /// How tall the header stands: the button's own row, or nothing where
    /// the list drops from it.
    private double HeaderHeight => Drops ? 0 : LayoutPieceKind.FieldPoints;

    private double HairlineHeight => Drops ? 0 : Hairline;

    /// Where the header's top stands, over the button's own row.
    private double HeaderTop => Control.MidY - (HeaderHeight / 2);

    #endregion

    #region Actions - Placing

    /// Where the list stands once grown out of its button.
    internal LayoutExtensionsListPlacement Placed() {
        var rows = Math.Min(contentHeight, Math.Max(RowHeight * LeastRows, RowsRoom()));
        var height = HeaderHeight + HairlineHeight + rows;
        var y = Drops ? GrowsUp ? Control.Y - DropGap - rows : Control.MaxY + DropGap
            : GrowsUp ? HeaderTop + HeaderHeight - height : HeaderTop;
        return new(new LayoutFrame(X, y, Width, height), GrowsUp, Drops, HeaderHeight, HairlineHeight, rows);
    }

    /// How tall the rows may stand: a bar's set number of rows, as far as the
    /// room past the button allows; or under the header the rest of a rail's
    /// region, or of the room from the button's row to the region's far end.
    private double RowsRoom() {
        if (Drops) {
            var free = GrowsUp ? Control.Y : Facts.Height - Control.MaxY;
            return Math.Min(RowHeight * BarRows, free - DropGap - Margin);
        }
        var header = HeaderHeight + Hairline;
        if (Facts.Form.IsRail) return Facts.Height - (2 * Margin) - header;
        return (GrowsUp ? HeaderTop + HeaderHeight - Margin : Facts.Height - HeaderTop - Margin) - header;
    }

    #endregion
}
