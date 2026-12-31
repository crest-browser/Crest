using CrestCore.Application;

namespace CrestCore.Contracts;

/// A Space's Library list on the person's local calendar, newest first.
/// A visit reads its search and filters from the window. Without one the
/// answer is an unfiltered, read-only preview. History and All include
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
    LibraryVisit? Visit) : Query<UtilityListAnswer> {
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
        var answer = List(context, calendar, draft?.SearchText.Trim() ?? "", draft?.Chips ?? []);
        // A slow sort can finish after a lock, a dismissal or a newer search.
        return Visit is null || Visit.Current(app.Device) is not null ? answer : EmptyAnswer("", null);
    }

    private UtilityListAnswer List(UtilityListContext context, UtilityCalendar calendar, string trimmed, IReadOnlyList<LibraryChip> chips) {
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

        var archive = new List<LibraryRecord>();
        var history = new List<LibraryRecord>(Visit is not null && Surface.Includes(UtilitySurface.History) ? matched.Count : 0);
        var files = new List<LibraryRecord>();
        var byAddress = new Dictionary<string, UtilityEntry>(StringComparer.Ordinal);
        foreach (var entry in matched) {
            if (Visit is not null) {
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
        var sections = GroupByTime(NewestFirst(matched), calendar);
        return new UtilityListSections(Surface, refreshesAt, sections, review);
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
    private static IEnumerable<UtilityEntry> NewestFirst(List<UtilityEntry> entries) {
        for (var i = 1; i < entries.Count; i++)
            if (entries[i].Date > entries[i - 1].Date)
                return entries.OrderByDescending(static entry => entry.Date);
        return entries;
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
