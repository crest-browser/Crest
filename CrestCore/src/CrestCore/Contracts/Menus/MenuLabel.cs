namespace CrestCore.Contracts;

/// Localized text sources for menu rows built by the core. A label is plain
/// English, a whole-number format spelling `%lld` once, or a text format
/// spelling `%@` once. A label travels as its index in `All`, so `All` is
/// append-only.
public sealed class MenuLabel {
    #region Static Variables

    public static readonly MenuLabel StopSharing = new(
        name: "stopSharing",
        text: "Stop Sharing",
        textComment: "Stops the tab sharing a tab takes part in.");
    public static readonly MenuLabel CopyLinkUrl = new(name: "copyLinkUrl", text: "Copy Link URL");
    public static readonly MenuLabel PinTab = new(name: "pinTab", text: "Pin Tab");
    public static readonly MenuLabel PinTabs = new(name: "pinTabs", text: "Pin %lld Tabs");
    public static readonly MenuLabel TabsSelected = new(name: "tabsSelected", text: "%lld tabs selected");
    public static readonly MenuLabel DeleteSpace = new(name: "deleteSpace", text: "Delete “%@”…");

    public static IReadOnlyList<MenuLabel> All { get; } = [
        StopSharing,
        CopyLinkUrl,
        PinTab,
        PinTabs,
        TabsSelected,
        DeleteSpace
    ];

    #endregion

    #region Variables

    /// The label's stable name.
    public string Name { get; }

    /// The English source text, plain or with one `%lld` or `%@` placeholder.
    [Localized(AllowsFormat = true)]
    public string Text { get; }

    /// The optional note for translators.
    public string? TextComment { get; }

    #endregion

    #region Constructors

    private MenuLabel(string name, string text, string? textComment = null) {
        Name = name;
        Text = text;
        TextComment = textComment;
    }

    #endregion

    #region Actions - Lookup

    /// The label with `name`, or null when no label carries it.
    public static MenuLabel? Named(string? name) => All.FirstOrDefault(label => label.Name == name);

    #endregion

    #region Actions - Titles

    /// A plain menu title using this label.
    public MenuTitle Plain() {
        if (Text.Contains("%lld", StringComparison.Ordinal) || Text.Contains("%@", StringComparison.Ordinal))
            throw new InvalidOperationException($"{Name}: a formatted menu label requires its argument.");
        return new MenuLabelTitle(this);
    }

    /// A counted menu title formatting this label with `count`.
    public MenuTitle WithCount(int count) {
        if (!Text.Contains("%lld", StringComparison.Ordinal))
            throw new InvalidOperationException($"{Name}: this menu label does not take a count.");
        return new MenuCountTitle(this, count);
    }

    /// A named menu title formatting this label with `argument`.
    public MenuTitle WithName(string argument) {
        ArgumentNullException.ThrowIfNull(argument);
        if (!Text.Contains("%@", StringComparison.Ordinal))
            throw new InvalidOperationException($"{Name}: this menu label does not take a text argument.");
        return new MenuNamedTitle(this, argument);
    }

    #endregion
}
