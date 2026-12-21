namespace CrestCore.Contracts;

/// What a button of the window's chrome does when pressed, as a piece of the
/// layout stands for it: in its cell, and from a row's More menu once the row
/// folds the piece away, where it works from a menu. A button the menu bar
/// has a command for runs that command, `Shortcut`, so the button, the menu
/// bar and its keys share one title, symbol and action. Each platform runs
/// every command through its visitor, so a command added here fails to
/// compile until each platform runs it. A command travels as its index in
/// `All`, so `All` is append-only.
[HasVisitor]
public sealed class LayoutCommand {
    #region Static Variables

    /// Goes back to the page before.
    public static readonly LayoutCommand GoBack = new(name: "goBack", shortcut: ShortcutCommand.Back);

    /// Goes forward to the page after.
    public static readonly LayoutCommand GoForward = new(name: "goForward", shortcut: ShortcutCommand.Forward);

    /// Loads the page again, or stops it while it loads.
    public static readonly LayoutCommand ReloadOrStop = new(name: "reloadOrStop",
        shortcut: ShortcutCommand.ReloadPage, whileLoading: ShortcutCommand.StopLoading);

    /// Shows or hides the sidebar.
    public static readonly LayoutCommand ToggleSidebar = new(name: "toggleSidebar",
        shortcut: ShortcutCommand.ToggleSidebar);

    /// Shows the site's permissions, identity and passwords beside the
    /// button, so it never works from a menu. In an address field it shows
    /// only while the field shows a site.
    public static readonly LayoutCommand ShowSiteControls = new(name: "showSiteControls", worksFromMenu: false, showsWithSite: true);

    /// Opens a new tab in the shown Space.
    public static readonly LayoutCommand OpenNewTab = new(name: "openNewTab", shortcut: ShortcutCommand.NewTab);

    /// Opens the shown Space's Library, or closes it.
    public static readonly LayoutCommand ToggleLibrary = new(name: "toggleLibrary", opensLibrary: true, carriesNewFiles: true);

    /// Lays every Space out over the window, or puts them away.
    public static readonly LayoutCommand ShowSpaceManager = new(name: "showSpaceManager",
        shortcut: ShortcutCommand.ShowSpaces);

    /// Opens the Library on the downloads. New files pile on its button,
    /// taking them from the Library's.
    public static readonly LayoutCommand ShowDownloads = new(name: "showDownloads",
        shortcut: ShortcutCommand.ShowDownloads, opensLibrary: true, carriesNewFiles: true);

    /// Shares the shown page's cleaned link.
    public static readonly LayoutCommand SharePage = new(name: "sharePage", shortcut: ShortcutCommand.SharePage);

    /// Copies the shown page's cleaned link. In an address field it shows
    /// only while the field shows a site, and gives way to the address in a
    /// narrow field.
    public static readonly LayoutCommand CopyLink = new(name: "copyLink",
        shortcut: ShortcutCommand.CopyPageLink, showsWithSite: true, givesWayWhenNarrow: true);

    /// Opens the Library on the shown Space's archive of closed tabs.
    public static readonly LayoutCommand ShowArchive = new(name: "showArchive",
        shortcut: ShortcutCommand.ShowArchive, opensLibrary: true);

    /// Opens the Library on the shown Space's history.
    public static readonly LayoutCommand ShowHistory = new(name: "showHistory",
        shortcut: ShortcutCommand.ShowHistory, opensLibrary: true);

    /// Lists the shown Space's extensions beside the button, so it never
    /// works from a menu.
    public static readonly LayoutCommand ListExtensions = new(name: "listExtensions", worksFromMenu: false);

    public static IReadOnlyList<LayoutCommand> All { get; } = [
        GoBack, GoForward, ReloadOrStop, ToggleSidebar, ShowSiteControls, OpenNewTab, ToggleLibrary, ShowSpaceManager,
        ShowDownloads, SharePage, CopyLink, ShowArchive, ShowHistory, ListExtensions
    ];

    #endregion

    #region Variables

    public string Name { get; }

    /// The menu bar's command the button runs, whose title, symbol and keys
    /// it shares, and which says whether it can run now; null for a button
    /// the menu bar has no command for: the Library, Site Controls and
    /// Extensions.
    public ShortcutCommand? Shortcut { get; }

    /// The menu bar's command the button runs instead while it can run, or
    /// null for a button that always runs `Shortcut`: Reload stops a page
    /// while it loads.
    public ShortcutCommand? WhileLoading { get; }

    /// Whether a row's More menu runs the command once the row folds its
    /// button away. One that shows what it opens beside its button doesn't.
    public bool WorksFromMenu { get; }

    /// Whether the command opens the Library, or a part of it.
    public bool OpensLibrary { get; }

    /// Whether new files can pile on its button, their count drawn over its
    /// corner.
    public bool CarriesNewFiles { get; }

    /// Whether its button in an address field shows only while the field
    /// shows a site and isn't being edited, as the site's own buttons do.
    public bool ShowsWithSite { get; }

    /// Whether its button, kept at an address field's edge, leaves the
    /// field to the address where the field is too narrow to keep it, and
    /// comes back while the pointer is over the field.
    public bool GivesWayWhenNarrow { get; }

    #endregion

    #region Constructors

    private LayoutCommand(string name, ShortcutCommand? shortcut = null, ShortcutCommand? whileLoading = null,
        bool worksFromMenu = true, bool opensLibrary = false, bool carriesNewFiles = false, bool showsWithSite = false,
        bool givesWayWhenNarrow = false) {
        Name = name;
        Shortcut = shortcut;
        WhileLoading = whileLoading;
        WorksFromMenu = worksFromMenu;
        OpensLibrary = opensLibrary;
        CarriesNewFiles = carriesNewFiles;
        ShowsWithSite = showsWithSite;
        GivesWayWhenNarrow = givesWayWhenNarrow;
    }

    #endregion
}
