using CrestCore.Contracts;

namespace CrestCore.Application;

/// The shown Space as a field that grows into a list of every Space, or a
/// crest in a cell down a rail.
///
/// The field shows the Space's name beside its crest from three columns
/// wide. Its list is the field's own plate grown toward the free room: down
/// from a control in the upper half of its region and up from one in the
/// lower half, at least as wide as a list of names needs, and beside a rail,
/// away from the window's edge, level with its cell.
internal sealed class LayoutSpaceSelector(LayoutPiece piece) : LayoutComponent(piece) {
    #region Static Variables

    /// How many columns wide the field stands before it shows the Space's
    /// name beside its crest.
    private const int NamedColumns = 3;

    /// How wide the list stands at least, how tall each of its rows, and
    /// how far its rows stand inside the plate.
    private const double ListLeastWidth = 212;
    private const double ListRowHeight = 32;
    private const double ListInset = 6;

    /// The line between the list's header and its rows.
    private const double ListHairline = 1;

    /// The fewest rows the list shows before the rest scroll, and how many a
    /// bar's shows, which keeps no room of its own for them: a half row more
    /// than ten, so a longer list shows it scrolls.
    private const int ListLeastRows = 3;
    private const double BarListRows = 10.5;

    /// The room between one row and the next, and between the plate and its
    /// region's ends.
    private static double ListRowGap => DesignSpacing.ExtraExtraSmall.Points;
    private static double ListMargin => DesignSpacing.Small.Points;

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) {
        var height = slot.Form.IsRail ? LayoutPieceKind.UnitPoints : LayoutPieceKind.FieldPoints;
        return Placed(slot, slot.Given.CenteredDown(height), radius: slot.ChipRadius);
    }

    #endregion

    #region Actions - Showing the Space

    /// Whether the field shows the Space's name beside its crest, standing
    /// `width` wide in `form`: from three columns, and never down a rail.
    internal static bool ShowsName(LayoutForm form, double width) =>
        !form.IsRail && width >= LayoutPieceKind.Span(NamedColumns);

    #endregion

    #region Actions - Opening the List

    /// Where the list `facts` describe stands once grown out of its control:
    /// its header over the control's own row, and below or above it as many
    /// rows as the room it grows into holds, at least `ListLeastRows`.
    internal static LayoutSpaceList List(LayoutSpaceListFacts facts) {
        var control = facts.Control;
        var header = LayoutPieceKind.FieldPoints;
        var growsUp = control.MidY > facts.Height / 2;
        var rows = Math.Max(facts.Spaces, 0);
        var content = (rows * ListRowHeight) + (Math.Max(rows - 1, 0) * ListRowGap) + (2 * ListInset);
        var rowsHeight = Math.Min(content, Math.Max(ListRowHeight * ListLeastRows, RowsRoom(facts, growsUp)));
        var width = Math.Max(control.Width, ListLeastWidth);
        var height = header + ListHairline + rowsHeight;
        double x;
        double headerY;
        if (facts.Form.IsRail) {
            x = facts.OpensTrailing ? control.MaxX + ListMargin : control.X - ListMargin - width;
            headerY = control.MidY - (header / 2);
        } else {
            var reach = Math.Max(ListMargin, facts.Width - ListMargin - width);
            x = width > control.Width ? Math.Min(Math.Max(ListMargin, control.X), reach) : control.X;
            headerY = control.Y;
        }
        var y = growsUp ? headerY + header - height : headerY;
        return new(new LayoutFrame(x, y, width, height), growsUp, header, ListHairline, rowsHeight, content,
            ListRowHeight, ListRowGap, ListInset);
    }

    /// How tall the list's rows may stand as `facts` place it: a bar's set
    /// number of rows, or under the header the rest of a rail's region or of
    /// the room from the control to the region's far end.
    private static double RowsRoom(LayoutSpaceListFacts facts, bool growsUp) {
        if (facts.InBar) return ListRowHeight * BarListRows;
        var header = LayoutPieceKind.FieldPoints + ListHairline;
        if (facts.Form.IsRail) return facts.Height - (2 * ListMargin) - header;
        return (growsUp ? facts.Control.MaxY - ListMargin : facts.Height - facts.Control.Y - ListMargin) - header;
    }

    #endregion
}
