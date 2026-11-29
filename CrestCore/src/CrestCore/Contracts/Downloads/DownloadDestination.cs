namespace CrestCore.Contracts;

/// Where a finished download can go from its row. Each platform offers its own
/// subset on `DevicePlatform.DownloadDestinations` and opens the one chosen
/// through its performer, which has a method for every member, so "Show in
/// Finder" and "Show in Explorer" are each the platform's own. `All` is
/// append-only, since a destination travels as its index.
[HasPerformer]
public sealed class DownloadDestination {
    #region Static Variables

    public static readonly DownloadDestination Open = new(name: "open", title: "Open",
        symbol: "arrow.up.forward.square");
    public static readonly DownloadDestination RevealInFinder = new(name: "revealInFinder",
        title: "Show in Finder", symbol: "magnifyingglass");
    public static readonly DownloadDestination QuickLook = new(name: "quickLook", title: "Quick Look",
        symbol: "eye");
    public static readonly DownloadDestination Share = new(name: "share", title: "Share…",
        symbol: "square.and.arrow.up");
    public static readonly DownloadDestination Files = new(name: "files", title: "Save to Files…",
        symbol: "folder.badge.plus");
    public static readonly DownloadDestination RevealInExplorer = new(name: "revealInExplorer",
        title: "Show in Explorer", symbol: "magnifyingglass");

    public static IReadOnlyList<DownloadDestination> All { get; } =
        [Open, RevealInFinder, QuickLook, Share, Files, RevealInExplorer];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized]
    public string Title { get; }

    /// The SF Symbol beside the destination's title.
    public string Symbol { get; }

    #endregion

    #region Constructors

    private DownloadDestination(string name, string title, string symbol) {
        Name = name;
        Title = title;
        Symbol = symbol;
    }

    #endregion

    #region Actions - Lookup

    public static DownloadDestination? Named(string? name) => All.FirstOrDefault(destination => destination.Name == name);

    #endregion
}
