namespace CrestCore.Contracts;

/// What a button of the window's chrome does when pressed, as a piece of the
/// layout stands for it: in its cell, and from a row's More menu once the row
/// folds the piece away, where it works from a menu. Each platform runs
/// every command through its visitor, so a command added here fails to
/// compile until each platform runs it. A command travels as its index in
/// `All`, so `All` is append-only.
[HasVisitor]
public sealed class LayoutCommand {
    #region Static Variables

    /// Goes back to the page before.
    public static readonly LayoutCommand GoBack = new(name: "goBack");

    /// Goes forward to the page after.
    public static readonly LayoutCommand GoForward = new(name: "goForward");

    /// Loads the page again, or stops it loading.
    public static readonly LayoutCommand ReloadOrStop = new(name: "reloadOrStop");

    /// Shows or hides the sidebar.
    public static readonly LayoutCommand ToggleSidebar = new(name: "toggleSidebar");

    /// Shows the site's permissions, identity and passwords beside the
    /// button, so it never works from a menu.
    public static readonly LayoutCommand ShowSiteControls = new(name: "showSiteControls", worksFromMenu: false);

    /// Opens a new tab in the shown Space.
    public static readonly LayoutCommand OpenNewTab = new(name: "openNewTab");

    /// Opens the shown Space's Library, or closes it.
    public static readonly LayoutCommand ToggleLibrary = new(name: "toggleLibrary", opensLibrary: true);

    /// Lays every Space out over the window, or puts them away.
    public static readonly LayoutCommand ShowSpaceManager = new(name: "showSpaceManager");

    /// Opens the Library on the downloads.
    public static readonly LayoutCommand ShowDownloads = new(name: "showDownloads", opensLibrary: true);

    /// Shares the shown page's cleaned link.
    public static readonly LayoutCommand SharePage = new(name: "sharePage");

    /// Copies the shown page's cleaned link.
    public static readonly LayoutCommand CopyLink = new(name: "copyLink");

    /// Opens the Library on the shown Space's archive of closed tabs.
    public static readonly LayoutCommand ShowArchive = new(name: "showArchive", opensLibrary: true);

    /// Opens the Library on the shown Space's history.
    public static readonly LayoutCommand ShowHistory = new(name: "showHistory", opensLibrary: true);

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

    /// Whether a row's More menu runs the command once the row folds its
    /// button away. One that shows what it opens beside its button doesn't.
    public bool WorksFromMenu { get; }

    /// Whether the command opens the Library, or a part of it.
    public bool OpensLibrary { get; }

    #endregion

    #region Constructors

    private LayoutCommand(string name, bool worksFromMenu = true, bool opensLibrary = false) {
        Name = name;
        WorksFromMenu = worksFromMenu;
        OpensLibrary = opensLibrary;
    }

    #endregion
}
