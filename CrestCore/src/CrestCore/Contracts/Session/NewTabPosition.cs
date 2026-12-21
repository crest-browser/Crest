namespace CrestCore.Contracts;

/// Where among the open tabs a new tab the person opens goes: at the top,
/// after the current tab, or at the bottom. The stored preferences spell a
/// position as its `Name`, so a name never changes. A position travels as its
/// index in `All`, so `All` is append-only.
public sealed class NewTabPosition {
    #region Static Variables

    public static readonly NewTabPosition Top = new(name: "top", title: "Top", insertionIndex: null);

    public static readonly NewTabPosition AfterCurrent = new(name: "afterCurrent", title: "After current tab",
        insertionIndex: null, placesAfterCurrent: true);

    public static readonly NewTabPosition Bottom = new(name: "bottom", title: "Bottom", insertionIndex: int.MaxValue);

    public static IReadOnlyList<NewTabPosition> All { get; } = [Top, Bottom, AfterCurrent];

    #endregion

    #region Variables

    public string Name { get; }

    /// What the tab settings call the position.
    [Localized]
    public string Title { get; }

    /// Where in the open tabs `BrowserTabCollection.InsertTab` puts a tab at
    /// this position, when this position is not after the current tab: null
    /// for the top of its section, and past its end for the bottom.
    internal int? InsertionIndex { get; }

    internal bool PlacesAfterCurrent { get; }

    #endregion

    #region Constructors

    private NewTabPosition(string name, string title, int? insertionIndex, bool placesAfterCurrent = false) {
        Name = name;
        Title = title;
        InsertionIndex = insertionIndex;
        PlacesAfterCurrent = placesAfterCurrent;
    }

    #endregion

    #region Actions - Lookup

    public static NewTabPosition? Named(string? name) => All.FirstOrDefault(position => position.Name == name);

    #endregion
}
