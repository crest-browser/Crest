namespace CrestCore.Contracts;

/// What the Space Selector's list grows out of, as the platform lays it
/// out: its closed control at `Control`, standing in `Form`, `InBar` where
/// that is across a bar, in a region `Width` by `Height`, which stands
/// against the window's leading edge where `OpensTrailing`, listing
/// `Spaces` Spaces.
public sealed record LayoutSpaceListFacts(
    LayoutFrame Control, LayoutForm Form, bool InBar, double Width, double Height, bool OpensTrailing, int Spaces);

/// Where the Space Selector's list stands once grown: `Frame`, growing up
/// from a foot where `GrowsUp`, its header `HeaderHeight` tall over a
/// `Hairline`, then its rows in `RowsHeight` of their `ContentHeight`,
/// scrolling where that is more, each row `RowHeight` tall and `RowGap`
/// from the next, `Inset` inside the plate.
public sealed record LayoutSpaceList(
    LayoutFrame Frame, bool GrowsUp, double HeaderHeight, double Hairline, double RowsHeight, double ContentHeight,
    double RowHeight, double RowGap, double Inset);
