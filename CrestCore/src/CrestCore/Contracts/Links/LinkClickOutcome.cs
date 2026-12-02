namespace CrestCore.Contracts;

/// What a click with modifier keys held opens a link in, as the preview of a
/// hovered link names it. An outcome travels as its index in `All`, so `All`
/// is append-only.
public sealed class LinkClickOutcome {
    #region Static Variables

    public static readonly LinkClickOutcome Peek = new(name: "peek", title: "Peek");
    public static readonly LinkClickOutcome BackgroundTab = new(name: "backgroundTab", title: "Background Tab");
    public static readonly LinkClickOutcome NewTab = new(name: "newTab", title: "New Tab");
    public static readonly LinkClickOutcome QuickWindow = new(name: "quickWindow", title: "Quick Window");

    public static IReadOnlyList<LinkClickOutcome> All { get; } = [Peek, BackgroundTab, NewTab, QuickWindow];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized]
    public string Title { get; }

    #endregion

    #region Constructors

    private LinkClickOutcome(string name, string title) {
        Name = name;
        Title = title;
    }

    #endregion

    #region Actions - Lookup

    public static LinkClickOutcome? Named(string? name) => All.FirstOrDefault(outcome => outcome.Name == name);

    #endregion
}
