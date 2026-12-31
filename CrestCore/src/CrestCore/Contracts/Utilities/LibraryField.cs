namespace CrestCore.Contracts;

#region Types

/// A criterion in the current view. Values within one field are alternatives,
/// exclusions veto a match, and different fields narrow each other.
public sealed record LibraryChip(LibraryField Field, UtilityFilter? Choice, string Value, bool Excluded,
    DateTimeOffset? Start, DateTimeOffset? Until);

/// The identity and timestamp of a record as reviewed. A page revisited or
/// archived again after the review is a different target.
public sealed record LibraryRecord(Guid Id, DateTimeOffset Date);

public sealed record LibrarySelection(Guid ProfileId, IReadOnlyList<LibraryRecord> History,
    IReadOnlyList<LibraryRecord> Archive, IReadOnlyList<LibraryRecord> Downloads);

#endregion

/// A filter offered by a Library view. Both interfaces use the same choices,
/// editor and membership rules. New fields append to All.
public sealed class LibraryField {
    #region Static Variables

    public static readonly LibraryField Website = new("website", "Website", "globe", suggestsHosts: true,
        matches: (entry, chip) => string.Equals(entry.Host, chip.Value, StringComparison.OrdinalIgnoreCase));
    public static readonly LibraryField Date = new("date", "Date", "calendar",
        [UtilityFilter.RecentToday, UtilityFilter.Yesterday, UtilityFilter.RecentPastWeek, UtilityFilter.RecentPastMonth],
        offersRange: true, matches: (entry, chip) => entry.Date >= chip.Start && entry.Date < chip.Until);
    public static readonly LibraryField Kind = new("kind", "Kind", "square.stack",
        [UtilityFilter.Visits, UtilityFilter.Archived, UtilityFilter.Files]);
    public static readonly LibraryField Title = new("title", "Title", "textformat",
        matches: (entry, chip) => entry.TitleContains(chip.Value));
    public static readonly LibraryField Address = new("address", "URL", "link",
        matches: (entry, chip) => entry.AddressContains(chip.Value));
    public static readonly LibraryField Visits = new("visits", "Visits", "clock.arrow.circlepath",
        [UtilityFilter.Once, UtilityFilter.Repeated, UtilityFilter.Frequent]);
    public static readonly LibraryField Reason = new("reason", "Archive Reason", "archivebox", UtilityFilter.Archive);
    public static readonly LibraryField Status = new("status", "Download Status", "arrow.down.circle",
        [.. UtilityFilter.Downloads, UtilityFilter.Failed, UtilityFilter.Canceled]);
    public static readonly LibraryField FileType = new("fileType", "File Type", "doc",
        matches: (entry, chip) => entry.ExtensionMatches(chip.Value));

    public static IReadOnlyList<LibraryField> All { get; } =
        [Website, Date, Kind, Title, Address, Visits, Reason, Status, FileType];

    #endregion

    #region Variables

    public string Name { get; }
    [Localized]
    public string Label { get; }
    public string Symbol { get; }
    internal IReadOnlyList<UtilityFilter> Choices { get; }
    public bool AcceptsText => Choices.Count == 0;
    public bool NamesText => AcceptsText && !SuggestsHosts;
    public bool SuggestsHosts { get; }
    public bool OffersRange { get; }
    private readonly Func<UtilityEntry, LibraryChip, bool>? matches;

    #endregion

    #region Constructors

    private LibraryField(string name, string label, string symbol, IReadOnlyList<UtilityFilter>? choices = null,
        bool suggestsHosts = false, bool offersRange = false, Func<UtilityEntry, LibraryChip, bool>? matches = null) {
        Name = name;
        Label = label;
        Symbol = symbol;
        Choices = choices ?? [];
        SuggestsHosts = suggestsHosts;
        OffersRange = offersRange;
        this.matches = matches;
    }

    #endregion

    #region Actions - Filtering

    public static LibraryField? Named(string? name) => All.FirstOrDefault(field => field.Name == name);

    internal LibraryChip? Typed(string text, bool excluded) =>
        AcceptsText && text.Trim() is { Length: > 0 } value ? new(this, null, value, excluded, null, null) : null;

    internal bool Accepts(LibraryChip chip) {
        if (OffersRange && chip.Excluded) return false;
        if (chip.Choice is { } choice) return Choices.Contains(choice);
        return OffersRange ? chip.Start < chip.Until : AcceptsText && !string.IsNullOrWhiteSpace(chip.Value);
    }

    /// Website filters identify a host in the same case-insensitive way a
    /// matching entry does, including when the host was typed by hand.
    internal bool SameValue(LibraryChip first, LibraryChip second) =>
        first.Field == second.Field && first.Choice == second.Choice
        && string.Equals(first.Value, second.Value, SuggestsHosts ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal);

    /// Included values of this field are alternatives. A matching exclusion
    /// wins even when one of those values would otherwise admit the row.
    internal bool Includes(UtilityEntry entry, ReadOnlySpan<LibraryChip> chips, UtilityCalendar calendar) {
        bool required = false;
        bool included = false;
        foreach (var chip in chips) {
            if (!chip.Excluded) required = true;
            if (!Matches(entry, chip, calendar)) continue;
            if (chip.Excluded) return false;
            included = true;
        }
        return !required || included;
    }

    private bool Matches(UtilityEntry entry, LibraryChip chip, UtilityCalendar calendar) =>
        chip.Choice?.Includes(entry, calendar) ?? matches?.Invoke(entry, chip) == true;

    #endregion
}
