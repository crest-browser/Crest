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

    public UtilityListRow Row => row ?? HistoryRow(History!);
    public Guid Id => History?.Id ?? Row.Id;
    public HistoryEntryState? History { get; }
    private string? Host { get; }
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

    public static IEnumerable<UtilityEntry> FromArchive(SpaceState space, string text = "") {
        var counts = SyncedTabRestore.Counts(space);
        foreach (var entry in ArchivedPages(space)) {
            var host = HostOf(entry.Tab.Url);
            if (Matches(text, entry.Tab.DisplayTitle, entry.Tab.Url, host))
                yield return FromArchive(entry, SyncedTabRestore.Of(entry, counts), host);
        }
    }

    private static UtilityEntry FromArchive(ArchivedTabState archived, SyncedTabRestore? restoreGroup, string? host) {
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
            new UtilityFormattedText(UtilityLabel.RestoreTab, ArchiveTitle(archived.Tab)),
            "arrow.uturn.backward",
            archived,
            restoreGroup,
            TileSubtitleOf(reasonText, archived.ArchivedAt));
        return new(row, archived.Tab.DisplayTitle, archived.Tab.Url, archiveFilterGroup: archived.Reason.FilterGroup, host: host);
    }

    private static UtilityText ArchiveTitle(TabState tab) =>
        tab.NativeView is { } view && string.IsNullOrWhiteSpace(tab.CustomTitle)
            ? new UtilityNativeViewTitleText(view)
            : new UtilityLiteralText(tab.DisplayTitle);

    /// Search before allocating an entry. For an ordinary HTTP address the
    /// host is a slice of the URL and needs no string until the row is drawn.
    internal static void CollectHistory(UtilityListContext context, string text, List<UtilityEntry> entries) {
        var history = context.History;
        if (text.Length == 0) entries.EnsureCapacity(entries.Count + history.Count);
        for (int i = 0; i < history.Count; i++) {
            var visit = history[i];
            if (text.Length > 0 && !ContainsFolded(visit.Title, text) && !ContainsFolded(visit.Url, text)
                && !ContainsFolded(HistoryHost(visit), text)) continue;
            entries.Add(new(null, visit.Title, visit.Url, history: visit));
        }
    }

    private static UtilityText HistorySubtitle(HistoryEntryState entry, UtilityText host) =>
        entry.VisitCount > 1 ? new UtilityNamedCountText(UtilityLabel.HistoryVisits, host, entry.VisitCount) : host;

    private static HistoryUtilityRow HistoryRow(HistoryEntryState entry) {
        var host = new UtilityLiteralText(HostOf(entry.Url) ?? entry.Url);
        return new HistoryUtilityRow(
            entry.Id,
            entry.LastVisitedAt,
            entry.Title,
            HistorySubtitle(entry, host),
            new UtilityFormattedText(UtilityLabel.OpenHistoryEntry, new UtilityLiteralText(entry.Title)),
            "arrow.up.forward",
            entry.Url,
            TileSubtitleOf(host, entry.LastVisitedAt));
    }

    internal static void CollectDownloads(UtilityListContext context, string text, List<UtilityEntry> entries) {
        foreach (var download in context.Downloads) {
            var status = DownloadRowPresentation.SearchedStatusOf(download);
            if (!Matches(text, download.Filename, status, download.SourceHost)) continue;
            var row = new DownloadUtilityRow(download.Id, download.CreatedAt, download.Phase == DownloadPhase.Downloading);
            entries.Add(new(row, download.Filename, status, downloadPhase: download.Phase, host: download.SourceHost));
        }
    }

    /// A Library tile's line under its title: `lead`, then the time of day of
    /// `date`.
    internal static UtilityText TileSubtitleOf(UtilityText lead, DateTimeOffset date) =>
        new UtilityJoinedText(TextJoinStyle.MiddleDot, [lead, new UtilityDateText(date, DateTextStyle.Time)]);

    #endregion

    #region Actions - Search

    private static bool Matches(string query, string title, string? secondary, string? host) =>
        query.Length == 0 || ContainsFolded(title, query) || ContainsFolded(secondary, query) || ContainsFolded(host, query);

    public bool MatchesHost(string value) => History is { } visit
        ? HistoryHost(visit) is { IsEmpty: false } host && host.Equals(value, StringComparison.OrdinalIgnoreCase)
        : string.Equals(Host, value, StringComparison.OrdinalIgnoreCase);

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
        var visits = archived.Visits as List<LibraryRecord> ?? [];
        visits.Add(new(visit.Id, visit.LastVisitedAt));
        if (archived.History?.LastVisitedAt >= visit.LastVisitedAt) return;
        var latest = visit.LastVisitedAt > archived.Date ? visit.LastVisitedAt : archived.Date;
        var reason = new UtilityArchiveReasonText(archived.ArchivedTab.Reason);
        var host = new UtilityLiteralText(HostOf(visit.Url) ?? visit.Url);
        row = archived with {
            Visits = visits,
            HasHistory = true,
            History = visit,
            Date = latest,
            Subtitle = new UtilityJoinedText(TextJoinStyle.MiddleDot, [reason, HistorySubtitle(visit, host)]),
            AccessibilityLabel = new UtilityFormattedText(UtilityLabel.RestoreTabInHistory, ArchiveTitle(archived.ArchivedTab.Tab)),
            TileSubtitle = TileSubtitleOf(reason, latest)
        };
    }

    internal static bool ContainsFolded(string? text, string query) =>
        ContainsFolded(text.AsSpan(), query);

    private static bool ContainsFolded(ReadOnlySpan<char> text, string query) =>
        !text.IsEmpty && CultureInfo.InvariantCulture.CompareInfo.IndexOf(text, query, SearchOptions) >= 0;

    private static ReadOnlySpan<char> HistoryHost(HistoryEntryState entry) =>
        TryFastAsciiHttpHost(entry.Url, out var host) ? host : new WebAddress(entry.Url).Host.AsSpan();

    internal static string? HostOf(string? url) {
        if (string.IsNullOrEmpty(url)) return null;
        return TryFastAsciiHttpHost(url, out var fastHost) ? fastHost.ToString() : new WebAddress(url).Host;
    }

    /// Extracts lowercase ASCII hosts from plain `http://` and `https://` URLs
    /// without allocating a `Uri`, falling back to `WebAddress` for ports,
    /// userinfo, IPv6 literals, uppercase hosts, percent escapes, or IDN.
    private static bool TryFastAsciiHttpHost(string url, out ReadOnlySpan<char> host) {
        host = default;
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
        host = rest[..end];
        return true;
    }

    #endregion
}
