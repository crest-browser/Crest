using CrestCore.Application;

namespace CrestCore.Contracts;

/// A visit pages through the window's filtered Library. A preview reads only
/// the first page. Sorting and grouping run outside the lock on a snapshot.
[RefreshedBy(
    typeof(ArchiveChanged),
    typeof(DownloadUpdated),
    typeof(DownloadsRemoved),
    typeof(HistoryChanged),
    typeof(LibraryDraftChanged),
    typeof(MenuReplied),
    typeof(WindowChanged),
    typeof(WindowClosed),
    typeof(SpaceLockChanged),
    typeof(SpaceSettingsChanged),
    typeof(SpacesChanged),
    typeof(WorkspaceChanged),
    typeof(WorkspaceClosed),
    typeof(WorkspaceOpened))]
public sealed record UtilityList(
    Guid WorkspaceId,
    Guid SpaceId,
    UtilitySurface Surface,
    DateTimeOffset Now,
    DateTimeOffset LocalMidnight,
    DateTimeOffset NextLocalMidnight,
    int UtcOffsetMinutes,
    LibraryVisit? Visit,
    LibraryPage? Page = null) : Query<UtilityListAnswer> {
    #region Types

    /// One index per open view. Keep the source lists, never the session or
    /// the rendered history rows. Recheck the unlocked snapshot on every read.
    internal sealed record Pages(UtilityList Query, IReadOnlyList<HistoryEntryState>? History,
        IReadOnlyList<ArchivedTabState>? Archive, IReadOnlyList<DownloadState> Downloads,
        List<UtilityEntry> Entries, int Version, DateTimeOffset? RefreshesAt);

    #endregion

    #region Static Variables

    private const int PageSize = 200;

    #endregion

    #region Variables

    /// Only reading the Space holds the app lock.
    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override UtilityListAnswer Answer(CrestApp app) {
        ArgumentNullException.ThrowIfNull(Surface);
        var draft = Visit?.Shown(app.Device, WorkspaceId, SpaceId, Surface);
        if (Visit is not null && draft is null) return EmptyAnswer("", null);
        if (UtilityListContext.Read(app, WorkspaceId, SpaceId, Surface) is not { } context ||
            draft is not null && draft.ProfileId != context.Space.ProfileId) return EmptyAnswer("", null);

        var calendar = new UtilityCalendar(Now, LocalMidnight, NextLocalMidnight, UtcOffsetMinutes);
        Pages? cached = null;
        if (Page is not null) {
            lock (app.Device.Gate) cached = Visit?.Current(app.Device)?.Library.Pages;
        }
        Pages? index = null;
        var answer = cached is not null && cached.Query == this with { Page = null } &&
            (cached.History is null || cached.History == context.History) &&
            (cached.Archive is null || cached.Archive == context.Space.ArchivedTabs) && cached.Downloads.SequenceEqual(context.Downloads)
            ? Slice(cached.Entries, cached.Version, calendar, cached.RefreshesAt, null)
            : List(context, calendar, draft?.SearchText.Trim() ?? "", draft?.Chips ?? [], out index);

        if (Visit is null) return answer;
        lock (app.Device.Gate) {
            if (Visit.Current(app.Device) is not { } view) return EmptyAnswer("", null);
            if (Page is null) view.Library.Pages = index;
            return answer;
        }
    }

    private UtilityListAnswer List(UtilityListContext context, UtilityCalendar calendar, string trimmed,
        IReadOnlyList<LibraryChip> chips, out Pages? index) {
        index = null;
        var matched = new List<UtilityEntry>();
        Surface.Collect(context, trimmed, matched);
        // Time can change membership only for entries matching the text.
        // Compute expiry before dropping rows outside the selected dates.
        var refreshesAt = RefreshMoment(matched, calendar, chips);
        if (chips.Count > 0) {
            var fields = chips.GroupBy(chip => chip.Field).Select(group => (group.Key, Chips: group.ToArray())).ToArray();
            matched.RemoveAll(entry => {
                foreach (var group in fields)
                    if (!group.Key.Includes(entry, group.Chips, calendar)) return true;
                return false;
            });
        }
        if (matched.Count == 0) {
            return EmptyAnswer(trimmed, refreshesAt, chips.Count > 0);
        }

        var reviewing = Visit is not null && Page is null;
        List<LibraryRecord> archive = [];
        List<LibraryRecord> history = [with(capacity: reviewing && Surface.ReadsHistory ? matched.Count : 0)];
        List<LibraryRecord> files = [];
        Dictionary<string, UtilityEntry> byAddress = [with(StringComparer.Ordinal)];
        foreach (var entry in matched) {
            if (reviewing) {
                var target = new LibraryRecord(entry.Id, entry.Date);
                if (entry.History is not null) history.Add(target);
                if (entry.DownloadPhase is { IsLive: false }) files.Add(target);
                if (entry.ArchiveFilterGroup is not null) archive.Add(target);
            }
            if (entry.ArchiveFilterGroup is null) continue;
            if (Surface.GathersLists && entry.Address is { } url && new WebAddress(url).Normalized is { } address
                && (!byAddress.TryGetValue(address, out var existing) || existing.Date < entry.Date)) byAddress[address] = entry;
        }
        // Filter first. A matching archive cannot hide an unrelated visit or
        // admit a nonmatching visit into the deletion preview. Every matching
        // visit to an archived page joins its row, so All lists the page once.
        if (byAddress.Count > 0) {
            matched.RemoveAll(entry => {
                if (entry.History is not { } visit || !byAddress.TryGetValue(visit.Url, out var archived)) return false;
                archived.IncludeVisit(visit);
                return true;
            });
        }
        int count = history.Count + archive.Count + files.Count;
        LibraryReview? review = Visit is not null && count > 0
            ? new(count, history.Count, archive.Count, files.Count, new(Visit, new(context.Space.ProfileId, history, archive, files)))
            : null;
        var entries = NewestFirst(matched);
        int version = 0;
        if (Visit is not null && (Page is not null || entries.Count > PageSize)) {
            // Reject a continuation if membership or ordering changed between reads.
            var stamp = new HashCode();
            foreach (var entry in entries) {
                stamp.Add(entry.Id);
                stamp.Add(entry.Date);
            }
            version = stamp.ToHashCode();
            if (Page is null) index = new(this, Surface.ReadsHistory ? context.History : null,
                Surface.ReadsArchive ? context.Space.ArchivedTabs : null, context.Downloads, entries, version, refreshesAt);
        }
        return Slice(entries, version, calendar, refreshesAt, review);
    }

    private UtilityListAnswer Slice(List<UtilityEntry> entries, int version, UtilityCalendar calendar,
        DateTimeOffset? refreshesAt, LibraryReview? review) {
        int start = Page?.Offset ?? 0;
        if (start < 0 || start >= entries.Count || Page is not null && Page.Version != version) return EmptyAnswer("", null);
        int end = start + Math.Min(PageSize, entries.Count - start);
        var next = Visit is not null && end < entries.Count ? this with { Page = new(end, version) } : null;
        return new UtilityListSections(Surface, refreshesAt, GroupByTime(entries, start, end, calendar), review, next);
    }

    /// The next local midnight moves the time headings. A rolling date
    /// filter may lose an entry sooner.
    private static DateTimeOffset? RefreshMoment(IReadOnlyList<UtilityEntry> collected, UtilityCalendar calendar,
        IReadOnlyList<LibraryChip> chips) {
        if (collected.Count == 0 || calendar.NextMidnight <= calendar.Now) return null;
        var next = calendar.NextMidnight;
        foreach (var chip in chips) {
            if (chip.Choice is { } choice) next = choice.RefreshBy(next, collected, calendar);
        }
        return next;
    }

    /// A single history is normally in display order already. Merged and
    /// imported lists still need a stable sort when their dates overlap.
    private static List<UtilityEntry> NewestFirst(List<UtilityEntry> entries) {
        for (var i = 1; i < entries.Count; i++)
            if (entries[i].Date > entries[i - 1].Date)
                return [.. entries.OrderByDescending(static entry => entry.Date)];
        return entries;
    }

    private static List<UtilityListSection> GroupByTime(
        List<UtilityEntry> entries, int start, int end, UtilityCalendar calendar) {
        List<UtilityListSection> sections = [];
        while (start < end) {
            var date = entries[start].Date;
            var key = UtilityTimeSection.BucketKey(date, calendar);
            var heading = UtilityTimeSection.Of(date, calendar);
            List<UtilityListRow> rows = [with(capacity: Math.Min(end - start, 16))];
            do {
                rows.Add(entries[start++].Row);
            } while (start < end && UtilityTimeSection.BucketKey(entries[start].Date, calendar) == key);
            sections.Add(new(heading.Id, heading.Section, heading.Title, heading.Caption, heading.SortDate, rows));
        }
        return sections;
    }

    private UtilityListEmpty EmptyAnswer(string trimmedQuery, DateTimeOffset? refreshesAt, bool filtered = false) {
        if (trimmedQuery.Length > 0) {
            return new(Surface, refreshesAt, "magnifyingglass", new UtilityLabelText(UtilityLabel.NoResults),
                new UtilitySurfaceNoResultsText(Surface, new UtilityLiteralText(trimmedQuery)));
        }
        return filtered
            ? new(Surface, refreshesAt, Surface.Symbol, new UtilityLabelText(UtilityLabel.NoResults),
                new UtilityLabelText(UtilityLabel.NoFilteredItems))
            : new(Surface, refreshesAt, Surface.Symbol, new UtilitySurfaceEmptyTitleText(Surface),
                new UtilitySurfaceEmptyDescriptionText(Surface));
    }

    #endregion
}
