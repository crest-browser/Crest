using System.Runtime.CompilerServices;

using CrestCore.Application;

namespace CrestCore.Contracts;

/// The same unlocked snapshot supplies a list's rows and the websites its
/// filter offers. A website search reads the addresses without building rows.
internal sealed record UtilityListContext(
    SpaceState Space,
    IReadOnlyList<HistoryEntryState> History,
    IReadOnlyList<DownloadState> Downloads) {
    #region Static Variables

    // The positions belong to one immutable archive. Never share a window's
    // query, matching visits or mutable row presentations with another view.
    private static readonly ConditionalWeakTable<IReadOnlyList<ArchivedTabState>, Dictionary<string, int>> Archives = new();

    #endregion

    #region Variables

    internal int? ArchiveLimit { get; private init; }

    #endregion

    #region Actions - Reading

    /// Only reading the Space and its download snapshot holds
    /// the app lock. A locked Space or one pending deletion lists nothing.
    internal static UtilityListContext? Read(CrestApp app, Guid workspaceId, Guid spaceId, UtilitySurface surface) {
        SessionState session;
        SpaceState space;
        IReadOnlyList<DownloadState> downloads;
        lock (app.Gate) {
            var authority = app.Device.Workspace(workspaceId);
            session = authority.Current;
            space = session.KnownSpace(spaceId);
            if (authority.IsLocked(space) || session.PendingDeletion(space.Id) is not null) return null;
            downloads = surface.ReadsDownloads ? app.Downloads.Ledger.LibraryItems(space.ProfileId) : [];
        }
        return new(space, surface.ReadsHistory ? session.GroupHistory(space) : [], downloads);
    }

    /// Match after filtering. Only a complete set of archived pages can
    /// reuse the index. A filter can make an older copy the one that wins.
    internal void JoinVisits(List<UtilityEntry> entries, bool unfiltered) {
        if (History.Count == 0 || Space.ArchivedTabs.Count == 0) return;
        // Archive is the first source. Removing later visits leaves its slots in place.
        int count = entries.FindIndex(static entry => entry is not UtilityEntry.ArchivedPage);
        if (count <= 0) return;
        var addresses = unfiltered
            ? Archives.GetOrAdd(Space.ArchivedTabs, static (_, rows) => Index(rows.Entries, rows.Count), (Entries: entries, Count: count))
            : Index(entries, count);
        entries.RemoveAll(entry => {
            if (entry.History is not { } visit || !addresses.TryGetValue(visit.Url, out int slot)) return false;
            ((UtilityEntry.ArchivedPage)entries[slot]).IncludeVisit(visit);
            return true;
        });
    }

    private static Dictionary<string, int> Index(List<UtilityEntry> entries, int count) {
        Dictionary<string, int> addresses = new(count, StringComparer.Ordinal);
        for (int i = 0; i < count; i++) {
            if (entries[i].Address is { } url && new WebAddress(url).Normalized is { } address
                && (!addresses.TryGetValue(address, out int previous) || entries[previous].Date < entries[i].Date)) addresses[address] = i;
        }
        return addresses;
    }

    /// Downloads never merge. An old archived page can rise on a recent
    /// visit, so keep both sources complete when the preview joins them.
    internal UtilityListContext Preview(UtilitySurface surface, int limit) {
        bool joins = surface.GathersLists && Space.ArchivedTabs.Count > 0 && History.Count > 0;
        return new(Space, joins ? History : Newest(History, limit, static visit => visit.LastVisitedAt),
            Newest(Downloads, limit, static item => item.CreatedAt)) {
            ArchiveLimit = joins ? null : limit
        };
    }

    /// Restores and imports can arrive out of order. Preserve source order
    /// for equal dates, including ties at the page boundary.
    private static IReadOnlyList<T> Newest<T>(IReadOnlyList<T> items, int limit, Func<T, DateTimeOffset> date) {
        if (items.Count <= limit) return items;
        for (int i = 1; i < items.Count; i++)
            if (date(items[i]) > date(items[i - 1])) return [.. items.OrderByDescending(date).Take(limit)];
        return [.. items.Take(limit)];
    }

    #endregion
}
