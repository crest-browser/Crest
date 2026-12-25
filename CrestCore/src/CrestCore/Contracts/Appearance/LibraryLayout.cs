namespace CrestCore.Contracts;

/// How the Library lays out what it lists: in rows, as the sidebar lists its
/// tabs, or in tiles two to a row that show each file and page larger. The
/// choice holds for every Space and window on this device. The device store
/// spells a layout as its `Name`, so a name never changes, and a layout
/// travels as its index in `All`, so `All` is append-only.
public sealed class LibraryLayout {
    #region Static Variables

    /// Rows, as the sidebar lists its tabs; the layout a device starts with.
    public static readonly LibraryLayout List = new(name: "list", title: "List", showTitle: "Show as List", symbol: "list.bullet");
    public static readonly LibraryLayout Grid = new(name: "grid", title: "Grid", showTitle: "Show as Grid",
        symbol: "square.grid.2x2");

    public static IReadOnlyList<LibraryLayout> All { get; } = [List, Grid];

    #endregion

    #region Variables

    public string Name { get; }

    /// What the layout is called.
    [Localized]
    public string Title { get; }

    /// The action that puts the Library in this layout.
    [Localized]
    public string ShowTitle { get; }

    /// The SF Symbol that stands for the layout.
    public string Symbol { get; }

    #endregion

    #region Constructors

    private LibraryLayout(string name, string title, string showTitle, string symbol) {
        Name = name;
        Title = title;
        ShowTitle = showTitle;
        Symbol = symbol;
    }

    #endregion

    #region Actions - Lookup

    public static LibraryLayout? Named(string? name) => All.FirstOrDefault(layout => layout.Name == name);

    #endregion
}
