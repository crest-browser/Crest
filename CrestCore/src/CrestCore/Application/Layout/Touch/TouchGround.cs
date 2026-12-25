using CrestCore.Contracts;

namespace CrestCore.Application;

/// The room each edge has in a window arranged by touch, counted from the
/// window's leading side. The layout's own sides are the window's left and
/// right, whichever way it reads.
internal sealed record TouchGround(TouchWindowPlacement Placement, TouchEditorFacts Editor) {
    #region Actions - Reading

    /// The side along `edge`, or null where it is closed or no side.
    public TouchSidePlacement? Side(LayoutEdge edge) =>
        Placement.Sidebar?.Edge == edge ? Placement.Sidebar : Placement.OtherSide?.Edge == edge ? Placement.OtherSide : null;

    /// The bar along `edge`, or null where it is closed or no bar.
    public TouchBarPlacement? Bar(LayoutEdge edge) =>
        Placement.Top?.Edge == edge ? Placement.Top : Placement.Bottom?.Edge == edge ? Placement.Bottom : null;

    /// Whether the side along `edge` stands where the window reads from.
    private bool StartsWindow(LayoutEdge edge) => (edge == LayoutEdge.Leading) != Editor.ReadsRightToLeft;

    #endregion

    #region Actions - Measuring

    /// The room `edge` has, out to the window's own: the system's column where
    /// the device draws it, and what lies past the page anywhere else.
    public LayoutFrame Room(LayoutEdge edge) {
        if (edge == Placement.Column?.Edge) return Editor.Column ?? LayoutFrame.Zero;
        var (window, page) = (Editor.Window, Editor.Page);
        if (!edge.IsSide) return edge == LayoutEdge.Top
            ? page with { Y = window.Y, Height = page.Y - window.Y } : page with { Y = page.MaxY, Height = window.MaxY - page.MaxY };
        return StartsWindow(edge)
            ? window with { Width = page.X - window.X } : window with { X = page.MaxX, Width = window.MaxX - page.MaxX };
    }

    /// The room along `edge` that what stands there may fill, in from its ends.
    public LayoutFrame Reach(LayoutEdge edge) {
        var room = Room(edge);
        if (Side(edge) is { } side) return side.IsRail ? room : room.Grown(-LayoutGrid.Inset, 0);
        if (Bar(edge) is not { } bar) return room;
        double Inset(bool atStart) => LayoutEdge.All.Any(side => side.IsSide && StartsWindow(side) == atStart && Side(side) is not null)
            ? TouchLayoutSizes.BarInsetBesideSide : TouchLayoutSizes.BarInset;
        return room.Inset(leading: Inset(atStart: true) + bar.StartInset, trailing: Inset(atStart: false));
    }

    #endregion
}
