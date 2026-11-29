namespace CrestCore.Contracts;

/// Fixed words used by the palette. Labels travel by index in the append-only list.
public sealed class PaletteLabel {
    #region Static Variables

    /// The palette’s accessible dialog title.
    public static readonly PaletteLabel DialogTitle = new(name: "dialogTitle", text: "Command Palette");

    /// The accessible name of the results list.
    public static readonly PaletteLabel ResultsTitle = new(name: "resultsTitle", text: "Results");

    /// The accessible name of the provider chips.
    public static readonly PaletteLabel ProvidersTitle = new(name: "providersTitle", text: "Search providers");

    /// The accessible name of a close button.
    public static readonly PaletteLabel Close = new(name: "close", text: "Close");

    /// The Tab key shown in field hints.
    public static readonly PaletteLabel TabKey = new(name: "tabKey", text: "Tab");

    /// The name of the inline completion action.
    public static readonly PaletteLabel AcceptCompletion = new(name: "acceptCompletion", text: "Accept URL completion");

    /// The help text for the inline completion.
    public static readonly PaletteLabel AcceptCompletionHelp = new(name: "acceptCompletionHelp", text: "Accept URL completion (Tab or Right Arrow)");

    /// The placeholder before narrowing.
    public static readonly PaletteLabel Placeholder = new(name: "placeholder", text: "Search or Enter URL…");

    /// The tooltip for leaving a scope.
    public static readonly PaletteLabel ShowAllResults = new(name: "showAllResults", text: "Show all results");

    /// The labels in wire order.
    public static IReadOnlyList<PaletteLabel> All { get; } =
        [DialogTitle, ResultsTitle, ProvidersTitle, Close, TabKey, AcceptCompletion, AcceptCompletionHelp, Placeholder, ShowAllResults];

    #endregion

    #region Variables

    /// The stable name of the label.
    public string Name { get; }

    /// The English text and its catalog key.
    [Localized]
    public string Text { get; }

    #endregion

    #region Constructors

    /// Creates one fixed label.
    private PaletteLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion

    #region Actions - Lookup

    /// Finds a label by its stable name.
    public static PaletteLabel? Named(string? name) => All.FirstOrDefault(label => label.Name == name);

    #endregion
}
