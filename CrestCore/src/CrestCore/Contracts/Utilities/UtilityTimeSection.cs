using System.Globalization;

namespace CrestCore.Contracts;

#region Types

/// One resolved time-section heading for a moment in a utility list.
internal sealed record UtilityTimeHeading(
    string Id,
    UtilityTimeSection Section,
    string Title,
    int? Count,
    DateTimeOffset? MonthDate,
    DateTimeOffset SortDate);

#endregion

/// The time buckets a utility list groups its rows into, matching the Mac's
/// `BrowserUtilityTimeSection`: Today, days ago within the past week, weeks ago
/// up to six weeks, then calendar months. Each member carries its own matching
/// rule and heading builder over the caller-supplied local calendar. `All` is
/// append-only, since a section travels as its index.
public sealed class UtilityTimeSection {
    #region Types

    public enum Kinds { Today, DaysAgo, WeeksAgo, Month }

    #endregion

    #region Static Variables

    private const int DaysInWeek = 7;
    private const int DaysBeforeMonths = 42;

    public static readonly UtilityTimeSection Today = new(
        Kinds.Today,
        name: "today",
        title: "Today",
        titleFormat: null,
        matches: daysAgo => daysAgo == 0,
        describe: (self, _, _, calendar) => {
            var localToday = calendar.LocalMidnight.ToOffset(calendar.UtcOffset);
            return new($"day-{localToday:yyyy-MM-dd}", self, "Today", null, null, calendar.LocalMidnight);
        });

    public static readonly UtilityTimeSection DaysAgo = new(
        Kinds.DaysAgo,
        name: "daysAgo",
        title: null,
        titleFormat: "%lld days ago",
        matches: daysAgo => daysAgo is >= 1 and < DaysInWeek,
        describe: (self, daysAgo, _, calendar) => {
            var dayStart = calendar.LocalDayStart(daysAgo);
            var localDay = dayStart.ToOffset(calendar.UtcOffset);
            string label = daysAgo == 1
                ? "1 day ago"
                : $"{daysAgo.ToString(CultureInfo.InvariantCulture)} days ago";
            return new($"day-{localDay:yyyy-MM-dd}", self, label, daysAgo, null, dayStart);
        });

    public static readonly UtilityTimeSection WeeksAgo = new(
        Kinds.WeeksAgo,
        name: "weeksAgo",
        title: null,
        titleFormat: "%lld weeks ago",
        matches: daysAgo => daysAgo is >= DaysInWeek and < DaysBeforeMonths,
        describe: (self, daysAgo, _, calendar) => {
            int weeks = Math.Max(daysAgo / DaysInWeek, 1);
            string label = weeks == 1
                ? "1 week ago"
                : $"{weeks.ToString(CultureInfo.InvariantCulture)} weeks ago";
            return new($"week-{weeks.ToString(CultureInfo.InvariantCulture)}", self, label, weeks, null,
                calendar.LocalDayStart(weeks * DaysInWeek));
        });

    public static readonly UtilityTimeSection Month = new(
        Kinds.Month,
        name: "month",
        title: null,
        titleFormat: null,
        matches: daysAgo => daysAgo >= DaysBeforeMonths,
        describe: (self, _, moment, calendar) => {
            var local = calendar.LocalDateOf(moment);
            var monthStart = new DateTimeOffset(local.Year, local.Month, 1, 0, 0, 0, calendar.UtcOffset);
            string label = monthStart.ToString("MMMM yyyy", CultureInfo.InvariantCulture);
            return new($"month-{monthStart:yyyy-MM}", self, label, null, monthStart, monthStart);
        });

    public static IReadOnlyList<UtilityTimeSection> All { get; } = [Today, DaysAgo, WeeksAgo, Month];

    #endregion

    #region Variables

    private readonly Func<int, bool> matches;
    private readonly Func<UtilityTimeSection, int, DateTimeOffset, UtilityCalendar, UtilityTimeHeading> describe;

    public Kinds Kind { get; }
    public string Name { get; }

    /// The fixed heading for a section that does not take a count or month, or null.
    [Localized]
    public string? Title { get; }

    /// The localized count format (`%lld days ago`, `%lld weeks ago`), or null.
    [Localized(IsFormat = true)]
    public string? TitleFormat { get; }

    #endregion

    #region Constructors

    private UtilityTimeSection(Kinds kind, string name, string? title, string? titleFormat,
        Func<int, bool> matches, Func<UtilityTimeSection, int, DateTimeOffset, UtilityCalendar, UtilityTimeHeading> describe) {
        Kind = kind;
        Name = name;
        Title = title;
        TitleFormat = titleFormat;
        this.matches = matches;
        this.describe = describe;
    }

    #endregion

    #region Actions - Lookup

    public static UtilityTimeSection? Named(string? name) => All.FirstOrDefault(section => section.Name == name);

    #endregion

    #region Actions - Grouping

    /// The time-section heading for `moment` under `calendar`.
    internal static UtilityTimeHeading Of(DateTimeOffset moment, UtilityCalendar calendar) {
        int daysAgo = calendar.DaysAgo(moment);
        var section = All.First(candidate => candidate.matches(daysAgo));
        return section.describe(section, daysAgo, moment, calendar);
    }

    #endregion
}
