using CrestCore.Application;

namespace CrestCore.Contracts;

/// The file actions in Advanced settings, in the order the section presents them.
public sealed class PortabilityAction {
    #region Static Variables

    public static readonly PortabilityAction ExportBrowserData = new("exportBrowserData", "Export Browser Data…",
        "Crest Browser Data", "json", ExportFormat.BrowserData, "The browser-data file couldn’t be written.");
    public static readonly PortabilityAction ImportBrowserData = new("importBrowserData", "Import Browser Data…",
        "Crest Browser Data", "json", exportFormat: null, "Crest could not import this browser-data file.", "Reading browser data…",
        (portability, path) => portability.ReadArchive(path),
        spaces => $"Imported {spaces.Count} Spaces, {spaces.Sum(space => space.Tabs.Count)} tabs, and {spaces.Sum(space => space.History.Count)} history entries.");
    public static readonly PortabilityAction ExportBookmarks = new("exportBookmarks", "Export Bookmarks as HTML…",
        "HTML Bookmarks", "html", ExportFormat.Bookmarks, "The bookmarks file couldn’t be written.");
    public static readonly PortabilityAction ImportBookmarks = new("importBookmarks", "Import Bookmarks from HTML…",
        "HTML Bookmarks", "html", exportFormat: null, "Crest could not import this bookmarks file.", "Reading bookmarks…",
        (portability, path) => portability.ReadBookmarks(path),
        spaces => {
            int count = spaces.Sum(space => space.Tabs.Count);
            return count == 1 ? "Imported 1 bookmark." : $"Imported {count} bookmarks.";
        }, alternateExtension: "htm");

    public static IReadOnlyList<PortabilityAction> All { get; } =
        [ExportBrowserData, ImportBrowserData, ExportBookmarks, ImportBookmarks];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized]
    public string Title { get; }

    [Localized]
    public string FileDescription { get; }

    public string FileExtension { get; }
    public string? AlternateExtension { get; }
    public ExportFormat? ExportFormat { get; }

    [Localized]
    public string FailureMessage { get; }

    [Localized]
    public string ProgressMessage { get; }

    private readonly Func<Portability, string, IReadOnlyList<SpaceState>>? read;
    private readonly Func<IReadOnlyList<SpaceState>, string>? report;

    #endregion

    #region Constructors

    private PortabilityAction(string name, string title, string fileDescription, string fileExtension, ExportFormat? exportFormat,
        string failureMessage, string? progressMessage = null, Func<Portability, string, IReadOnlyList<SpaceState>>? read = null,
        Func<IReadOnlyList<SpaceState>, string>? report = null, string? alternateExtension = null) {
        Name = name;
        Title = title;
        FileDescription = fileDescription;
        FileExtension = fileExtension;
        AlternateExtension = alternateExtension;
        ExportFormat = exportFormat;
        FailureMessage = failureMessage;
        ProgressMessage = exportFormat?.PreparingMessage ?? progressMessage ?? "";
        this.read = read;
        this.report = report;
    }

    #endregion

    #region Actions - Lookup

    public static PortabilityAction? Named(string? name) => All.FirstOrDefault(action => action.Name == name);

    #endregion

    #region Actions - Importing

    internal DataPortabilityImport Read(Portability portability, string address) {
        if (read is null || report is null || !address.StartsWith("file://", StringComparison.OrdinalIgnoreCase)
            || !Uri.TryCreate(address, UriKind.Absolute, out var file) || !file.IsFile || file.Query.Length != 0 || file.Fragment.Length != 0)
            throw new Rejected(new FileUnreadable());
        var spaces = read(portability, file.LocalPath);
        return new(spaces, report(spaces));
    }

    #endregion
}
