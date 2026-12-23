namespace CrestCore.Contracts;

/// What part of the browser a command is about: the group it sits in on the
/// shortcut settings list and in the launcher. Sections are listed in `All`
/// order, and one with no command yet is left out.
public sealed class CommandSection {
    #region Static Variables

    public static readonly CommandSection Navigate = new(name: "navigate", title: "Navigate");
    public static readonly CommandSection Page = new(name: "page", title: "Page");
    public static readonly CommandSection CopyAndShare = new(name: "copyAndShare", title: "Copy and Share");
    public static readonly CommandSection Privacy = new(name: "privacy", title: "Privacy");
    public static readonly CommandSection Tabs = new(name: "tabs", title: "Tabs");
    public static readonly CommandSection Folders = new(name: "folders", title: "Folders");
    public static readonly CommandSection SplitView = new(name: "splitView", title: "Split View");
    public static readonly CommandSection Spaces = new(name: "spaces", title: "Spaces");
    public static readonly CommandSection Library = new(name: "library", title: "Library");
    public static readonly CommandSection Extensions = new(name: "extensions", title: "Extensions");
    public static readonly CommandSection Windows = new(name: "windows", title: "Windows");
    public static readonly CommandSection View = new(name: "view", title: "View");
    public static readonly CommandSection Developer = new(name: "developer", title: "Developer");
    public static readonly CommandSection Media = new(name: "media", title: "Media");
    public static readonly CommandSection Crest = new(name: "crest", title: "Crest");

    public static IReadOnlyList<CommandSection> All { get; } = [
        Navigate, Page, CopyAndShare, Privacy, Tabs, Folders, SplitView, Spaces, Library,
        Extensions, Windows, View, Developer, Media, Crest
    ];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized]
    public string Title { get; }

    #endregion

    #region Constructors

    private CommandSection(string name, string title) {
        Name = name;
        Title = title;
    }

    #endregion

    #region Actions - Lookup

    public static CommandSection? Named(string? name) => All.FirstOrDefault(section => section.Name == name);

    #endregion
}
