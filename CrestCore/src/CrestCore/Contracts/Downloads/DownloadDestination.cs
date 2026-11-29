namespace CrestCore.Contracts;

/// Where a finished download can go from its row. Each platform offers its own
/// subset on `DevicePlatform.DownloadDestinations`, and dispatches on `Kind` so
/// platform differences such as "Show in Finder" against "Show in Explorer"
/// stay in the core. `All` is append-only, since a destination travels as its
/// index.
public sealed class DownloadDestination {
    #region Types

    /// The platform operation a destination performs. `RevealInFinder` and
    /// `RevealInExplorer` share `Reveal`, so a platform implements one reveal
    /// path without naming a platform.
    public enum Kinds { Open, Reveal, QuickLook, Share, Files }

    #endregion

    #region Static Variables

    public static readonly DownloadDestination Open = new(Kinds.Open, name: "open", title: "Open",
        symbol: "arrow.up.forward.square");
    public static readonly DownloadDestination RevealInFinder = new(Kinds.Reveal, name: "revealInFinder",
        title: "Show in Finder", symbol: "magnifyingglass");
    public static readonly DownloadDestination QuickLook = new(Kinds.QuickLook, name: "quickLook", title: "Quick Look",
        symbol: "eye");
    public static readonly DownloadDestination Share = new(Kinds.Share, name: "share", title: "Share…",
        symbol: "square.and.arrow.up");
    public static readonly DownloadDestination Files = new(Kinds.Files, name: "files", title: "Save to Files…",
        symbol: "folder.badge.plus");
    public static readonly DownloadDestination RevealInExplorer = new(Kinds.Reveal, name: "revealInExplorer",
        title: "Show in Explorer", symbol: "magnifyingglass");

    public static IReadOnlyList<DownloadDestination> All { get; } =
        [Open, RevealInFinder, QuickLook, Share, Files, RevealInExplorer];

    #endregion

    #region Variables

    public Kinds Kind { get; }
    public string Name { get; }

    [Localized]
    public string Title { get; }

    /// The SF Symbol beside the destination's title.
    public string Symbol { get; }

    #endregion

    #region Constructors

    private DownloadDestination(Kinds kind, string name, string title, string symbol) {
        Kind = kind;
        Name = name;
        Title = title;
        Symbol = symbol;
    }

    #endregion

    #region Actions - Lookup

    public static DownloadDestination? Named(string? name) => All.FirstOrDefault(destination => destination.Name == name);

    #endregion
}
