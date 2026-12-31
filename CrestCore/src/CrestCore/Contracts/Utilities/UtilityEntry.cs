using System.Globalization;

namespace CrestCore.Contracts;

/// A collected entry's search and filter facts. A visit needs a presentation
/// only if it matches and is not folded into an archived tab.
internal sealed class UtilityEntry {
    #region Static Variables

    private const CompareOptions SearchOptions =
        CompareOptions.IgnoreCase | CompareOptions.IgnoreNonSpace | CompareOptions.IgnoreWidth;

    #endregion

    #region Variables

    private UtilityListRow? row;
    private List<LibraryRecord>? visits;

    public UtilityListRow Row => row ??= HistoryRow(History!, Host);
    public Guid Id => History?.Id ?? Row.Id;
    public HistoryEntryState? History { get; }
    public string? Host { get; }
    public string? Address => DownloadPhase is null ? secondarySearchText : null;
    public DateTimeOffset Date => History?.LastVisitedAt ?? Row.Date;
    public ArchiveFilterGroup? ArchiveFilterGroup { get; }
    public DownloadPhase? DownloadPhase { get; }

    private readonly string primarySearchText;
    private readonly string? secondarySearchText;

    #endregion

    #region Constructors

    private UtilityEntry(UtilityListRow? row, string primarySearchText, string? secondarySearchText,
        ArchiveFilterGroup? archiveFilterGroup = null, DownloadPhase? downloadPhase = null,
        HistoryEntryState? history = null, string? host = null) {
        this.row = row;
        History = history;
        Host = host;
        this.primarySearchText = primarySearchText;
        this.secondarySearchText = secondarySearchText;
        ArchiveFilterGroup = archiveFilterGroup;
        DownloadPhase = downloadPhase;
    }

    #endregion

    #region Actions - Building

    internal static IEnumerable<ArchivedTabState> ArchivedPages(SpaceState space) =>
        space.ArchivedTabs.Where(entry => entry.Tab.Surface != TabSurface.StartPage);

    public static IReadOnlyList<UtilityEntry> FromArchive(SpaceState space) {
        var counts = SyncedTabRestore.Counts(space);
        return [.. ArchivedPages(space).Select(entry => FromArchive(entry, SyncedTabRestore.Of(entry, counts)))];
    }

    private static UtilityEntry FromArchive(ArchivedTabState archived, SyncedTabRestore? restoreGroup) {
        string? host = HostOf(archived.Tab.Url);
        UtilityText reasonText = new UtilityArchiveReasonText(archived.Reason);
        UtilityText subtitle = host is not null
            ? new UtilityJoinedText(TextJoinStyle.MiddleDot, [reasonText, new UtilityLiteralText(host)])
            : reasonText;
        var row = new ArchiveUtilityRow(
            archived.Tab.Id,
            archived.ArchivedAt,
            archived.Tab.DisplayTitle,
            subtitle,
            archived.Reason.Symbol,
            archived.Reason.Tone,
            new UtilityFormattedText(UtilityLabel.RestoreTab, new UtilityLiteralText(archived.Tab.DisplayTitle)),
            "arrow.uturn.backward",
            archived,
            restoreGroup,
            TileSubtitleOf(reasonText, archived.ArchivedAt),
            []);
        return new(row, archived.Tab.DisplayTitle, archived.Tab.Url, archiveFilterGroup: archived.Reason.FilterGroup, host: host);
    }

    public static UtilityEntry FromHistory(HistoryEntryState entry) =>
        new(null, entry.Title, entry.Url, history: entry, host: HostOf(entry.Url));

    private static HistoryUtilityRow HistoryRow(HistoryEntryState entry, string? domain) {
        var host = new UtilityLiteralText(domain ?? entry.Url);
        UtilityText subtitle = entry.VisitCount > 1
            ? new UtilityNamedCountText(UtilityLabel.HistoryVisits, host, entry.VisitCount)
            : host;
        return new HistoryUtilityRow(
            entry.Id,
            entry.LastVisitedAt,
            entry.Title,
            subtitle,
            new UtilityFormattedText(UtilityLabel.OpenHistoryEntry, new UtilityLiteralText(entry.Title)),
            "arrow.up.forward",
            entry,
            TileSubtitleOf(host, entry.LastVisitedAt));
    }

    public static UtilityEntry FromDownload(DownloadState download, DevicePlatform platform) {
        var presentation = DownloadRowPresentation.Of(download, platform);
        var row = new DownloadUtilityRow(download.Id, download.CreatedAt, presentation);
        return new(row, download.Filename, DownloadRowPresentation.SearchedStatusOf(download), downloadPhase: download.Phase, host: download.SourceHost);
    }

    /// A Library tile's line under its title: `lead`, then the time of day of
    /// `date`.
    internal static UtilityText TileSubtitleOf(UtilityText lead, DateTimeOffset date) =>
        new UtilityJoinedText(TextJoinStyle.MiddleDot, [lead, new UtilityDateText(date, DateTextStyle.Time)]);

    #endregion

    #region Actions - Search

    /// Whether a diacritic- and case-folded search for trimmed `query` matches
    /// this entry, matching Foundation's `localizedStandardContains`.
    public bool Matches(string query) =>
        query.Length == 0 || ContainsFolded(primarySearchText, query) || ContainsFolded(secondarySearchText, query) || ContainsFolded(Host, query);

    public bool TitleContains(string value) => ContainsFolded(primarySearchText, value);

    public bool AddressContains(string value) => ContainsFolded(Address, value);

    public bool ExtensionMatches(string value) => DownloadPhase is not null
        && string.Equals(Path.GetExtension(primarySearchText).TrimStart('.'), value.TrimStart('.'), StringComparison.OrdinalIgnoreCase);

    /// A visit record joins the most recent matching archived tab. Its row
    /// keeps the record of every visit that joined it, which its menu removes,
    /// and shows the latest.
    public void IncludeVisit(HistoryEntryState visit) {
        if (row is not ArchiveUtilityRow archived) return;
        // Only this query builds the collection. The finished row exposes
        // the visits after grouping, so each append need not copy the prefix.
        (visits ??= []).Add(new(visit.Id, visit.LastVisitedAt));
        if (archived.History?.LastVisitedAt >= visit.LastVisitedAt) return;
        var latest = visit.LastVisitedAt > archived.Date ? visit.LastVisitedAt : archived.Date;
        row = archived with {
            Visits = visits,
            History = visit,
            Date = latest,
            TileSubtitle = TileSubtitleOf(new UtilityArchiveReasonText(archived.ArchivedTab.Reason), latest)
        };
    }

    internal static bool ContainsFolded(string? text, string query) =>
        !string.IsNullOrEmpty(text)
        && CultureInfo.InvariantCulture.CompareInfo.IndexOf(text, query, SearchOptions) >= 0;

    internal static string? HostOf(string? url) {
        if (string.IsNullOrEmpty(url)) return null;
        return TryFastAsciiHttpHost(url, out string? fastHost) ? fastHost : new WebAddress(url).Host;
    }

    /// Extracts lowercase ASCII hosts from plain `http://` and `https://` URLs
    /// without allocating a `Uri`, falling back to `WebAddress` for ports,
    /// userinfo, IPv6 literals, uppercase hosts, percent escapes, or IDN.
    private static bool TryFastAsciiHttpHost(string url, out string? host) {
        host = null;
        ReadOnlySpan<char> span = url.AsSpan();
        int start;
        if (span.StartsWith("https://", StringComparison.Ordinal)) {
            start = 8;
        } else if (span.StartsWith("http://", StringComparison.Ordinal)) {
            start = 7;
        } else {
            return false;
        }
        ReadOnlySpan<char> rest = span[start..];
        int end = 0;
        while (end < rest.Length) {
            char c = rest[end];
            if (c is '/' or '?' or '#') break;
            if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c is '.' or '-')) {
                return false;
            }
            end++;
        }
        if (end == 0 || rest[0] == '.' || rest[end - 1] == '.') return false;
        host = url.Substring(start, end);
        return true;
    }

    #endregion
}
