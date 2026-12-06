namespace CrestCore.Contracts;

/// The person's local calendar boundaries for one utility list query, supplied
/// by the platform so the core never reads a system time zone of its own.
internal sealed class UtilityCalendar {
    #region Static Variables

    private const int MaximumOffsetMinutes = 14 * 60;

    #endregion

    #region Variables

    /// The current instant the query evaluates against.
    public DateTimeOffset Now { get; }

    /// The UTC instant of local midnight starting today.
    public DateTimeOffset LocalMidnight { get; }

    /// The local UTC offset, clamped to the range `DateTimeOffset` supports.
    public TimeSpan UtcOffset { get; }

    /// The UTC instant of local midnight starting tomorrow, which the platform
    /// supplies because a daylight saving change makes today 23 or 25 hours long.
    public DateTimeOffset NextMidnight { get; }

    /// The inclusive cutoff for the Past Week filter (7 days before `Now`).
    public DateTimeOffset PastWeekCutoff => Now.AddDays(-7);

    /// The inclusive cutoff for the Past Month filter (1 calendar month before `Now`).
    public DateTimeOffset PastMonthCutoff => Now.ToOffset(UtcOffset).AddMonths(-1);

    #endregion

    #region Constructors

    public UtilityCalendar(DateTimeOffset now, DateTimeOffset localMidnight, DateTimeOffset nextLocalMidnight,
        int utcOffsetMinutes) {
        Now = now;
        LocalMidnight = localMidnight;
        // A next midnight that isn't after today's would never let the day end.
        NextMidnight = nextLocalMidnight > localMidnight ? nextLocalMidnight : localMidnight.AddDays(1);
        UtcOffset = TimeSpan.FromMinutes(Math.Clamp(utcOffsetMinutes, -MaximumOffsetMinutes, MaximumOffsetMinutes));
    }

    #endregion

    #region Actions - Calendar

    /// Whether `moment` falls on today's local calendar day.
    public bool IsSameDay(DateTimeOffset moment) => moment >= LocalMidnight && moment < NextMidnight;

    /// Whole calendar days between `moment` (clamped at `Now`) and today.
    public int DaysAgo(DateTimeOffset moment) {
        var shown = moment > Now ? Now : moment;
        if (shown >= LocalMidnight) return 0;
        return (int)Math.Ceiling((LocalMidnight - shown).TotalDays);
    }

    /// The local midnight `daysAgo` days before today.
    public DateTimeOffset LocalDayStart(int daysAgo) => LocalMidnight.AddDays(-daysAgo);

    /// Midday of the local day `daysAgo` days before today, which a platform
    /// names as that day even where a daylight saving change since then moved
    /// its midnight by an hour.
    public DateTimeOffset LocalMidday(int daysAgo) => LocalDayStart(daysAgo).AddHours(12);

    /// `moment` (clamped at `Now`) expressed in the person's local offset.
    public DateTimeOffset LocalDateOf(DateTimeOffset moment) => (moment > Now ? Now : moment).ToOffset(UtcOffset);

    #endregion
}
