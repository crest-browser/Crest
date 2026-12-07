using CrestCore.Application;

namespace CrestCore.Contracts;

/// What a Space's Archive, History, Downloads or Library list shows for
/// `Surface`, filtered by `Filter` and searched with `SearchText` against the
/// person's local calendar (`Now`, `LocalMidnight`, `NextLocalMidnight`,
/// `UtcOffsetMinutes`),
/// newest first and grouped by time section. History and the Library include
/// the Space group's shared history. A locked Space or one pending deletion
/// yields an empty answer. Refused with `UnknownSpace` for a Space the
/// workspace does not hold. Only reading the Space holds the core's lock;
/// sorting and grouping a long history run outside it, so a platform asks
/// from a background thread without holding up the core.
[RefreshedBy(
    typeof(ArchiveChanged),
    typeof(DownloadUpdated),
    typeof(DownloadsRemoved),
    typeof(HistoryChanged),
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
    UtilityFilter? Filter,
    string SearchText,
    DateTimeOffset Now,
    DateTimeOffset LocalMidnight,
    DateTimeOffset NextLocalMidnight,
    int UtcOffsetMinutes) : Query<UtilityListAnswer> {
    #region Variables

    /// Only reading the Space holds the app lock.
    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override UtilityListAnswer Answer(CrestApp app) {
        ArgumentNullException.ThrowIfNull(Surface);
        ArgumentNullException.ThrowIfNull(SearchText);

        var activeFilter = Surface.NormalizeFilter(Filter);
        string trimmed = SearchText.Trim();
        var calendar = new UtilityCalendar(Now, LocalMidnight, NextLocalMidnight, UtcOffsetMinutes);

        UtilityListContext context;
        lock (app.Gate) {
            var authority = app.Device.Workspace(WorkspaceId);
            var session = authority.Current;
            var space = session.KnownSpace(SpaceId);
            if (authority.IsLocked(space) || session.PendingDeletion(space.Id) is not null) {
                return EmptyAnswer(Surface, activeFilter, trimmed, refreshesAt: null);
            }
            // The ledger changes under the lock, so the list reads a copy of it.
            DownloadState[] downloads = [.. app.Downloads.Ledger.Items];
            context = new UtilityListContext(session, space, downloads, app.Device.Platform);
        }

        var collected = Surface.Collect(context);
        var refreshesAt = RefreshMoment(collected, activeFilter, calendar);
        var matched = new List<UtilityEntry>(collected.Count);
        foreach (var entry in collected) {
            if (entry.Matches(trimmed) && activeFilter.Includes(entry, calendar)) {
                matched.Add(entry);
            }
        }
        if (matched.Count == 0) {
            return EmptyAnswer(Surface, activeFilter, trimmed, refreshesAt);
        }

        var sections = GroupByTime(matched.OrderByDescending(static entry => entry.Date), calendar);
        return new UtilityListSections(Surface, activeFilter, refreshesAt, sections);
    }

    /// The next moment after `Now` that the answer changes with time alone:
    /// the next local midnight, which moves every heading, or the first moment
    /// a collected entry grows too old for `filter`. Null when nothing is
    /// collected.
    private static DateTimeOffset? RefreshMoment(IReadOnlyList<UtilityEntry> collected, UtilityFilter filter,
        UtilityCalendar calendar) {
        if (collected.Count == 0) return null;
        var refreshesAt = calendar.NextMidnight;
        foreach (var entry in collected) {
            if (filter.Expiry(entry, calendar) is { } expiry && expiry > calendar.Now && expiry < refreshesAt) {
                refreshesAt = expiry;
            }
        }
        return refreshesAt > calendar.Now ? refreshesAt : null;
    }

    private static IReadOnlyList<UtilityListSection> GroupByTime(IEnumerable<UtilityEntry> entries, UtilityCalendar calendar) {
        var headings = new List<UtilityTimeHeading>();
        var rowGroups = new List<List<UtilityListRow>>();
        var indexByKey = new Dictionary<long, int>();
        bool hasLast = false;
        long lastKey = 0;
        List<UtilityListRow>? lastRows = null;
        foreach (var entry in entries) {
            long key = UtilityTimeSection.BucketKey(entry.Date, calendar);
            if (hasLast && key == lastKey) {
                lastRows!.Add(entry.Row);
                continue;
            }
            if (!indexByKey.TryGetValue(key, out int groupIndex)) {
                groupIndex = headings.Count;
                indexByKey[key] = groupIndex;
                headings.Add(UtilityTimeSection.Of(entry.Date, calendar));
                lastRows = [];
                rowGroups.Add(lastRows);
            } else {
                lastRows = rowGroups[groupIndex];
            }
            hasLast = true;
            lastKey = key;
            lastRows.Add(entry.Row);
        }
        var sections = new UtilityListSection[headings.Count];
        for (int i = 0; i < headings.Count; i++) {
            var heading = headings[i];
            sections[i] = new UtilityListSection(
                heading.Id,
                heading.Section,
                heading.Title,
                heading.Caption,
                heading.SortDate,
                rowGroups[i]);
        }
        return sections;
    }

    private static UtilityListEmpty EmptyAnswer(UtilitySurface surface, UtilityFilter filter, string trimmedQuery,
        DateTimeOffset? refreshesAt) {
        if (trimmedQuery.Length > 0) {
            return new UtilityListEmpty(
                surface,
                filter,
                refreshesAt,
                "magnifyingglass",
                new UtilityLabelText(UtilityLabel.NoResults),
                new UtilitySurfaceNoResultsText(surface, new UtilityLiteralText(trimmedQuery)));
        }
        UtilityText description = filter == UtilityFilter.Everything
            ? new UtilitySurfaceEmptyDescriptionText(surface)
            : new UtilityLabelText(UtilityLabel.NoFilteredItems);
        return new UtilityListEmpty(surface, filter, refreshesAt, surface.Symbol, new UtilitySurfaceEmptyTitleText(surface),
            description);
    }

    #endregion
}
