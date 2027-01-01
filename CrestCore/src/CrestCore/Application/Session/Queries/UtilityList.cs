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
    typeof(SpaceAvailabilityChanged),
    typeof(SpaceGroupsChanged),
    typeof(SpacesChanged),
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
        List<UtilityEntry> Entries, int Version, DateTimeOffset? RefreshesAt, LibraryClearOffer? Offer, int RestoreThrough) {
        #region Actions - Refreshing

        internal Pages? Reuse(UtilityList query, UtilityListContext context, int depth, LibraryDraft draft) {
            if (History is not null && History != context.History ||
                Archive is not null && Archive != context.Space.ArchivedTabs || Downloads != context.Downloads ||
                Query != query with { Page = null, Now = Query.Now }) return null;
            if (Query.Now == query.Now) return this;
            // A forward clock change within the same filter interval leaves the index intact.
            return query.Page is null && query.Now > Query.Now && query.Now < RefreshesAt &&
                !draft.Chips.Any(static chip => chip.Field.OffersRange)
                ? this with { Query = query, RestoreThrough = depth } : null;
        }

        #endregion
    }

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
        int depth = 0;
        if (Visit is not null) {
            lock (app.Device.Gate) {
                if (Visit.Current(app.Device) is not { } shown) return EmptyAnswer("", null);
                cached = shown.Library.Pages;
                depth = shown.Library.Depth;
            }
        }
        var index = draft is null ? null : cached?.Reuse(this, context, depth, draft);
        var answer = index is not null
            ? Slice(index.Entries, index.Version, calendar, index.RefreshesAt, index.Offer, index.RestoreThrough)
            : List(context, calendar, draft?.SearchText.Trim() ?? "", draft?.Chips ?? [], depth, out index);

        if (Visit is null) return answer;
        lock (app.Device.Gate) {
            if (Visit.Current(app.Device) is not { } view) return EmptyAnswer("", null);
            var library = view.Library;
            if (Page is null) library.Pages = index;
            if (library.Pages is { } pages && (Page is null || Page.Version == pages.Version) && answer is UtilityListSections sections) {
                int end = sections.Next?.Page?.Offset ?? pages.Entries.Count;
                library.Depth = Math.Min(pages.Entries.Count, Math.Max(library.Depth, end));
            } else if (Page is null) library.Depth = 0;
            return answer;
        }
    }

    private UtilityListAnswer List(UtilityListContext context, UtilityCalendar calendar, string trimmed,
        IReadOnlyList<LibraryChip> chips, int depth, out Pages? index) {
        index = null;
        var matched = new List<UtilityEntry>();
        Surface.Collect(Visit is null ? context.Preview(Surface, PageSize) : context, trimmed, matched);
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

        int count = 0;
        Dictionary<string, UtilityEntry.ArchivedPage> byAddress = [with(StringComparer.Ordinal)];
        foreach (var entry in matched) {
            if (entry.DownloadPhase is not { IsLive: true }) count++;
            if (Surface.GathersLists && entry is UtilityEntry.ArchivedPage { Address: { } url } page
                && new WebAddress(url).Normalized is { } address &&
                (!byAddress.TryGetValue(address, out var existing) || existing.Date < page.Date)) byAddress[address] = page;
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
        LibraryClearOffer? review = Visit is not null && Page is null && count > 0 ? new(count, new(Visit)) : null;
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
        }
        if (review is not null || Page is null && Visit is not null && entries.Count > PageSize) {
            index = new(this, Surface.ReadsHistory ? context.History : null,
                Surface.ReadsArchive ? context.Space.ArchivedTabs : null, context.Downloads, entries, version, refreshesAt, review, depth);
        }
        return Slice(entries, version, calendar, refreshesAt, review, depth);
    }

    private UtilityListAnswer Slice(List<UtilityEntry> entries, int version, UtilityCalendar calendar,
        DateTimeOffset? refreshesAt, LibraryClearOffer? review, int restoreThrough) {
        int start = Page?.Offset ?? 0;
        if (start < 0 || start >= entries.Count || Page is not null && Page.Version != version) return EmptyAnswer("", null);
        // Batch only rows already on screen. Bound the transfer even for a fully scrolled history.
        int limit = Math.Clamp(restoreThrough - start, PageSize, 2 * PageSize);
        int end = start + Math.Min(limit, entries.Count - start);
        var next = Visit is not null && end < entries.Count ? this with { Page = new(end, version, end < restoreThrough) } : null;
        return new UtilityListSections(Surface, refreshesAt, GroupByTime(entries, start, end, calendar),
            Page is null ? review : null, next, FitsPreview: end <= PageSize);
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
