using System.Globalization;

namespace CrestCore.Contracts;

/// Keep source records in the index. Only the rows on screen need presentation.
internal abstract class UtilityEntry {
    #region Types

    internal sealed class ArchivedPage(ArchivedTabState archive, SyncedTabRestore? restore) : UtilityEntry {
        internal ArchivedTabState Archive => archive;
        public override Guid Id => archive.Tab.Id;
        public override DateTimeOffset Date => Latest is { } visit && visit.LastVisitedAt > archive.ArchivedAt
            ? visit.LastVisitedAt : archive.ArchivedAt;
        public override string? Address => archive.Tab.Url;
        protected override string Title => archive.Tab.DisplayTitle;
        public override ArchiveFilterGroup? ArchiveFilterGroup => archive.Reason.FilterGroup;
        public override UtilityListRow Row => row ??= ArchiveRow(archive, restore, Date, Latest);

        private ArchiveUtilityRow? row;
        private List<LibraryRecord>? visits;
        internal HistoryEntryState? Latest { get; private set; }
        internal IReadOnlyList<LibraryRecord> Visits => visits ?? (Latest is { } visit ? [Record(visit)] : []);

        /// Keep the common single visit without allocating a collection.
        internal void IncludeVisit(HistoryEntryState visit) {
            if (Latest is { } previous) {
                (visits ??= [Record(previous)]).Add(Record(visit));
                if (previous.LastVisitedAt >= visit.LastVisitedAt) return;
            }
            Latest = visit;
        }

        private static LibraryRecord Record(HistoryEntryState visit) => new(visit.Id, visit.LastVisitedAt);
    }

    private sealed class Visit(HistoryEntryState visit) : UtilityEntry {
        public override Guid Id => visit.Id;
        public override DateTimeOffset Date => visit.LastVisitedAt;
        public override string Address => visit.Url;
        protected override string Title => visit.Title;
        public override HistoryEntryState History => visit;
        public override UtilityListRow Row => HistoryRow(visit);
    }

    private sealed class File(DownloadState download) : UtilityEntry {
        public override Guid Id => download.Id;
        public override DateTimeOffset Date => download.CreatedAt;
        protected override string Title => download.Filename;
        protected override string? Host => download.SourceHost;
        public override DownloadPhase DownloadPhase => download.Phase;
        public override UtilityListRow Row => row ??= new DownloadUtilityRow(Id, Date, download.Phase == DownloadPhase.Downloading);
        private DownloadUtilityRow? row;
    }

    #endregion

    #region Static Variables

    private const CompareOptions SearchOptions =
        CompareOptions.IgnoreCase | CompareOptions.IgnoreNonSpace | CompareOptions.IgnoreWidth;

    #endregion

    #region Variables

    public abstract Guid Id { get; }
    public abstract DateTimeOffset Date { get; }
    public abstract UtilityListRow Row { get; }
    protected abstract string Title { get; }
    protected virtual string? Host => HostOf(Address);
    public virtual string? Address => null;
    public virtual HistoryEntryState? History => null;
    public virtual ArchiveFilterGroup? ArchiveFilterGroup => null;
    public virtual DownloadPhase? DownloadPhase => null;

    #endregion

    #region Actions - Building

    internal static IEnumerable<ArchivedTabState> ArchivedPages(SpaceState space) =>
        space.ArchivedTabs.Where(entry => entry.Tab.Surface != TabSurface.StartPage);

    public static IEnumerable<UtilityEntry> FromArchive(SpaceState space, string text = "", int? limit = null) {
        var counts = SyncedTabRestore.Counts(space);
        var pages = ArchivedPages(space);
        if (limit is { } size && space.ArchivedTabs.Count > size)
            pages = pages.OrderByDescending(static entry => entry.ArchivedAt).Take(size);
        foreach (var entry in pages) {
            if (text.Length == 0 || Matches(text, entry.Tab.DisplayTitle, entry.Tab.Url, HostOf(entry.Tab.Url)))
                yield return new ArchivedPage(entry, SyncedTabRestore.Of(entry, counts));
        }
    }

    private static ArchiveUtilityRow ArchiveRow(ArchivedTabState archived, SyncedTabRestore? restore, DateTimeOffset date,
        HistoryEntryState? visit) {
        var reason = new UtilityArchiveReasonText(archived.Reason);
        UtilityText? detail = visit is not null
            ? HistorySubtitle(visit, new UtilityLiteralText(HostOf(visit.Url) ?? visit.Url))
            : HostOf(archived.Tab.Url) is { } host ? new UtilityLiteralText(host) : null;
        return new(archived.Tab.Id, date, archived.Tab.DisplayTitle,
            detail is null ? reason : new UtilityJoinedText(TextJoinStyle.MiddleDot, [reason, detail]),
            archived.Reason.Symbol, archived.Reason.Tone,
            new UtilityFormattedText(visit is null ? UtilityLabel.RestoreTab : UtilityLabel.RestoreTabInHistory, ArchiveTitle(archived.Tab)),
            "arrow.uturn.backward", archived, restore, TileSubtitleOf(reason, date), HasHistory: visit is not null);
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
            entries.Add(new Visit(visit));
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
        var downloads = context.Downloads;
        if (text.Length == 0) entries.EnsureCapacity(entries.Count + downloads.Count);
        for (int i = 0; i < downloads.Count; i++) {
            var download = downloads[i];
            if (text.Length > 0 && !Matches(text, download.Filename, DownloadRowPresentation.SearchedStatusOf(download), download.SourceHost))
                continue;
            entries.Add(new File(download));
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

    public bool TitleContains(string value) => ContainsFolded(Title, value);

    public bool AddressContains(string value) => ContainsFolded(Address, value);

    public bool ExtensionMatches(string value) => DownloadPhase is not null
        && string.Equals(Path.GetExtension(Title).TrimStart('.'), value.TrimStart('.'), StringComparison.OrdinalIgnoreCase);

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
