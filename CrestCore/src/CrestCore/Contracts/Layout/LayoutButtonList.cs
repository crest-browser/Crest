namespace CrestCore.Contracts;

/// What a list a button opens grows out of, as the platform lays it out: the
/// button at `Control`, standing in `Form`, `InBar` where that is across a
/// bar or held in the address field, in a region `Width` by `Height`, which
/// stands against the window's leading edge where `OpensTrailing`.
public sealed record LayoutButtonListFacts(
    LayoutFrame Control, LayoutForm Form, bool InBar, double Width, double Height, bool OpensTrailing);

/// Where the Extensions list stands once grown out of its button: `Frame`,
/// growing up from a foot where `GrowsUp`, dropping from the button with no
/// header of its own where `Drops`, else its header `HeaderHeight` tall over
/// a `Hairline`, then its rows in `RowsHeight`, scrolling where they are
/// taller.
public sealed record LayoutExtensionsListPlacement(
    LayoutFrame Frame, bool GrowsUp, bool Drops, double HeaderHeight, double Hairline, double RowsHeight);

/// Where the Library's list of downloads stands beside its button: its
/// leading edge at `X`, `Width` wide, its edge nearest the button at
/// `NearEdge`, growing up from there where `GrowsUp`, its rows `Inset` in
/// from its edges.
public sealed record LayoutLibraryListPlacement(double X, double Width, double NearEdge, bool GrowsUp, double Inset);
