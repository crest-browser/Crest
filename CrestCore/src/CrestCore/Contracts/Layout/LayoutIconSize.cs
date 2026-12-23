namespace CrestCore.Contracts;

/// How large a piece that stands for Spaces draws their icons: as large as
/// the buttons beside it, or a step smaller or larger. The device store
/// spells a size as its `Name`, so a name never changes, and a size travels
/// as its index in `All`, so `All` is append-only.
public sealed class LayoutIconSize {
    #region Static Variables

    public static readonly LayoutIconSize Small = new(name: "small", title: "Small", scale: 0.8);

    /// As large as the buttons beside the piece, which every piece starts at.
    public static readonly LayoutIconSize Standard = new(name: "standard", title: "Default", scale: 1);

    public static readonly LayoutIconSize Large = new(name: "large", title: "Large", scale: 1.2);

    public static IReadOnlyList<LayoutIconSize> All { get; } = [Small, Standard, Large];

    #endregion

    #region Variables

    public string Name { get; }

    /// What the layout editor calls the size.
    [Localized]
    public string Title { get; }

    /// How many times the standard size the icons draw.
    public double Scale { get; }

    #endregion

    #region Constructors

    private LayoutIconSize(string name, string title, double scale) {
        Name = name;
        Title = title;
        Scale = scale;
    }

    #endregion

    #region Actions - Lookup

    public static LayoutIconSize? Named(string? name) => All.FirstOrDefault(size => size.Name == name);

    #endregion
}
