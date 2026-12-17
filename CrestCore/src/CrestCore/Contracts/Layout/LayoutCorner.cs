namespace CrestCore.Contracts;

/// One of the window's four corners, where a side meets a bar. A corner
/// belongs to its side, to its bar, or to itself, as its `LayoutCornerOwner`
/// says. The device store spells a corner as its `Name`, so a name never
/// changes, and a corner travels as its index in `All`, so `All` is
/// append-only.
public sealed class LayoutCorner {
    #region Static Variables

    public static readonly LayoutCorner TopLeading = new(name: "topLeading", side: LayoutEdge.Leading, bar: LayoutEdge.Top);

    public static readonly LayoutCorner TopTrailing = new(name: "topTrailing", side: LayoutEdge.Trailing, bar: LayoutEdge.Top);

    public static readonly LayoutCorner BottomLeading = new(name: "bottomLeading", side: LayoutEdge.Leading, bar: LayoutEdge.Bottom);

    public static readonly LayoutCorner BottomTrailing = new(name: "bottomTrailing", side: LayoutEdge.Trailing, bar: LayoutEdge.Bottom);

    public static IReadOnlyList<LayoutCorner> All { get; } = [TopLeading, TopTrailing, BottomLeading, BottomTrailing];

    #endregion

    #region Variables

    public string Name { get; }

    /// The side the corner closes.
    public LayoutEdge Side { get; }

    /// The bar the corner closes.
    public LayoutEdge Bar { get; }

    #endregion

    #region Constructors

    private LayoutCorner(string name, LayoutEdge side, LayoutEdge bar) {
        Name = name;
        Side = side;
        Bar = bar;
    }

    #endregion

    #region Actions - Lookup

    public static LayoutCorner? Named(string? name) => All.FirstOrDefault(corner => corner.Name == name);

    #endregion
}
