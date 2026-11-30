namespace CrestCore.Contracts;

/// The fixed words a browser window's caption controls, download feedback, and
/// native-view fallback card show and speak. Each member's `Text` matches the
/// Mac's String Catalog key verbatim where the Mac shows the same words. A
/// label travels as its index in `All`, so `All` is append-only.
public sealed class WindowChromeLabel {
    #region Static Variables

    /// The window caption button that minimizes the window.
    public static readonly WindowChromeLabel Minimize = new(name: "minimize", text: "Minimize");

    /// The window caption button that maximizes the window.
    public static readonly WindowChromeLabel Maximize = new(name: "maximize", text: "Maximize");

    /// What assistive technologies call the maximize button while the window is
    /// already maximized.
    public static readonly WindowChromeLabel Restore = new(name: "restore", text: "Restore");

    /// The tooltip of the maximize button while the window is already maximized.
    public static readonly WindowChromeLabel RestoreDown = new(name: "restoreDown", text: "Restore Down");

    /// The window caption button that closes the window.
    public static readonly WindowChromeLabel Close = new(name: "close", text: "Close");

    /// The notice shown and spoken when a download starts without a flight arc,
    /// as `BrowserMacDownloadFeedbackLayer` announces it.
    public static readonly WindowChromeLabel DownloadStarted = new(name: "downloadStarted", text: "Download started");

    /// The heading shown when a saved tab holds a native view this build does
    /// not know, as `BrowserNativeTabHost` displays it.
    public static readonly WindowChromeLabel UnsupportedNativeTabTitle = new(name: "unsupportedNativeTabTitle",
        text: "This tab needs a newer Crest");

    /// The explanation shown beneath `UnsupportedNativeTabTitle`, as
    /// `BrowserNativeTabHost` displays it.
    public static readonly WindowChromeLabel UnsupportedNativeTabDescription = new(
        name: "unsupportedNativeTabDescription", text: "Its content is still saved. Update Crest to open it.");

    /// The startup failure shown by the desktop interface when the core opens no workspace.
    public static readonly WindowChromeLabel WorkspaceNotOpened = new(name: "workspaceNotOpened",
        text: "The core opened no workspace.");

    /// The label for the address toolbar of an individual split card.
    public static readonly WindowChromeLabel SplitPageBar = new(name: "splitPageBar", text: "Page bar for %@");

    /// Every label, in the order their wire tags count.
    public static IReadOnlyList<WindowChromeLabel> All { get; } = [
        Minimize, Maximize, Restore, RestoreDown, Close, DownloadStarted, UnsupportedNativeTabTitle,
        UnsupportedNativeTabDescription, WorkspaceNotOpened, SplitPageBar
    ];

    #endregion

    #region Variables

    /// The label's stored spelling, which names it at the wire boundary.
    public string Name { get; }

    /// The English words, which are also their catalog key.
    [Localized(AllowsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private WindowChromeLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion

    #region Actions - Lookup

    /// The label `name` spells, or null for one this build does not know.
    public static WindowChromeLabel? Named(string? name) => All.FirstOrDefault(label => label.Name == name);

    #endregion
}
