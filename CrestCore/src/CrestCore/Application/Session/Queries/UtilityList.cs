using CrestCore.Application;

namespace CrestCore.Contracts;

/// What a Space's Archive, History, Downloads or Library list shows for
/// `Surface`, filtered by `Chips` and searched with `SearchText` against the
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
    string SearchText,
    DateTimeOffset Now,
    DateTimeOffset LocalMidnight,
    DateTimeOffset NextLocalMidnight,
    int UtcOffsetMinutes,
    IReadOnlyList<LibraryChip> Chips) : Query<UtilityListAnswer> {
    #region Variables

    /// Only reading the Space holds the app lock.
    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override UtilityListAnswer Answer(CrestApp app) {
        ArgumentNullException.ThrowIfNull(Surface);
        ArgumentNullException.ThrowIfNull(SearchText);

        string trimmed = SearchText.Trim();
        var calendar = new UtilityCalendar(Now, LocalMidnight, NextLocalMidnight, UtcOffsetMinutes);

        if (UtilityListContext.Read(app, WorkspaceId, SpaceId, Surface) is not { } context) {
            return EmptyAnswer(trimmed, refreshesAt: null);
        }

        if (Chips.Any(chip => !Surface.Fields.Contains(chip.Field) || !chip.Field.Accepts(chip))) {
            return EmptyAnswer(trimmed, refreshesAt: null, filtered: true);
        }
        var collected = Surface.Collect(context);
        var refreshesAt = RefreshMoment(collected, calendar);
        var fields = Chips.GroupBy(chip => chip.Field).ToArray();
        var matched = new List<UtilityEntry>(collected.Count);
        foreach (var entry in collected) {
            if (!entry.Matches(trimmed)) continue;
            bool included = true;
            foreach (var group in fields) {
                if (group.Key.Includes(entry, group, calendar)) continue;
                included = false;
                break;
            }
            if (included) matched.Add(entry);
        }
        if (matched.Count == 0) {
            return EmptyAnswer(trimmed, refreshesAt, Chips.Count > 0);
        }

        var archive = new List<LibraryRecord>();
        var history = new List<LibraryRecord>();
        var files = new List<LibraryRecord>();
        var byAddress = new Dictionary<string, UtilityEntry>(StringComparer.Ordinal);
        foreach (var entry in matched) {
            var target = new LibraryRecord(entry.Row.Id, entry.Date);
            if (entry.History is not null) history.Add(target);
            if (entry.DownloadPhase is { IsLive: false }) files.Add(target);
            if (entry.ArchiveFilterGroup is null) continue;
            archive.Add(target);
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
        var selection = new LibrarySelection(context.Space.ProfileId, history, archive, files);
        var sections = GroupByTime(matched.OrderByDescending(static entry => entry.Date), calendar);
        return new UtilityListSections(Surface, refreshesAt, sections, selection);
    }

    /// The next local midnight moves the time headings. A rolling date
    /// filter may lose an entry sooner.
    private DateTimeOffset? RefreshMoment(IReadOnlyList<UtilityEntry> collected, UtilityCalendar calendar) {
        if (collected.Count == 0 || calendar.NextMidnight <= calendar.Now) return null;
        var next = calendar.NextMidnight;
        foreach (var chip in Chips) {
            if (chip.Choice is { } choice) next = choice.RefreshBy(next, collected, calendar);
        }
        return next;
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
