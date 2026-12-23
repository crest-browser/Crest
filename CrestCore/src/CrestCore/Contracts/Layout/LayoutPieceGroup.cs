namespace CrestCore.Contracts;

/// A group of the pieces a person places, as the layout editor's tray lists
/// them: what the page shows, the tabs, the Spaces, the extras, and the
/// commands, each a button, which a search narrows as they grow in number.
/// Each lists its members in the order the tray shows them; a kind no group
/// lists, the window's buttons, is never offered, as every layout keeps it
/// where the window does. A group travels as its index in `All`, so `All`
/// is append-only.
public sealed class LayoutPieceGroup {
    #region Static Variables

    /// The address field, the page's own buttons and the extensions pinned
    /// beside them.
    public static readonly LayoutPieceGroup Page = new(name: "page", title: "Page", isSearchable: false,
        members: [LayoutPieceKind.AddressField, LayoutPieceKind.Navigation, LayoutPieceKind.PinnedExtensions]);

    public static readonly LayoutPieceGroup Tabs = new(name: "tabs", title: "Tabs", isSearchable: false,
        members: [LayoutPieceKind.OpenTabs, LayoutPieceKind.PinnedTabs]);

    public static readonly LayoutPieceGroup Spaces = new(name: "spaces", title: "Spaces", isSearchable: false,
        members: [LayoutPieceKind.SpaceSwitcher, LayoutPieceKind.SpaceSelector]);

    /// The widgets and the room that pushes pieces apart.
    public static readonly LayoutPieceGroup Extras = new(name: "extras", title: "Extras", isSearchable: false,
        members: [LayoutPieceKind.Widgets, LayoutPieceKind.FlexibleSpace]);

    /// Every button that runs a command, the Library's own together.
    public static readonly LayoutPieceGroup Commands = new(name: "commands", title: "Commands", isSearchable: true,
        members: [
            LayoutPieceKind.Back, LayoutPieceKind.Forward, LayoutPieceKind.Reload, LayoutPieceKind.SidebarButton,
            LayoutPieceKind.SiteControls, LayoutPieceKind.CopyLink, LayoutPieceKind.Share, LayoutPieceKind.NewTab,
            LayoutPieceKind.Library, LayoutPieceKind.Archive, LayoutPieceKind.History, LayoutPieceKind.Downloads,
            LayoutPieceKind.SpaceManager, LayoutPieceKind.Extensions
        ]);

    /// Every group, in the order the tray shows them.
    public static IReadOnlyList<LayoutPieceGroup> All { get; } = [Page, Tabs, Spaces, Extras, Commands];

    #endregion

    #region Variables

    public string Name { get; }

    /// What the tray calls the group.
    [Localized]
    public string Title { get; }

    /// Whether a search narrows the group.
    public bool IsSearchable { get; }

    /// The kinds in the group, in the order the tray shows them.
    public IReadOnlyList<LayoutPieceKind> Members { get; }

    #endregion

    #region Constructors

    private LayoutPieceGroup(string name, string title, bool isSearchable, IReadOnlyList<LayoutPieceKind> members) {
        Name = name;
        Title = title;
        IsSearchable = isSearchable;
        Members = members;
    }

    #endregion
}
