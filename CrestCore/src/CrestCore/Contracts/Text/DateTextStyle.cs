namespace CrestCore.Contracts;

#region Types

/// How a `DateTextStyle` formats the month component of a calendar date.
public enum DateMonthFormat {
    None,
    Wide,
    Abbreviated,
    Numeric
}

#endregion

/// A locale-formatted calendar date style carried by text-resolving unions.
/// `All` is append-only, since a style travels as its index.
public sealed class DateTextStyle {
    #region Static Variables

    public static readonly DateTextStyle MonthYear = new(
        name: "monthYear",
        includesYear: true,
        month: DateMonthFormat.Wide,
        includesDay: false,
        includesTime: false,
        jsYear: "numeric",
        jsMonth: "long",
        jsDay: null,
        jsHour: null,
        jsMinute: null);

    /// The day and its month, abbreviated: "Dec 3".
    public static readonly DateTextStyle MonthDay = new(
        name: "monthDay",
        includesYear: false,
        month: DateMonthFormat.Abbreviated,
        includesDay: true,
        includesTime: false,
        jsYear: null,
        jsMonth: "short",
        jsDay: "numeric",
        jsHour: null,
        jsMinute: null);

    /// The month's name alone: "December".
    public static readonly DateTextStyle MonthName = new(
        name: "monthName",
        includesYear: false,
        month: DateMonthFormat.Wide,
        includesDay: false,
        includesTime: false,
        jsYear: null,
        jsMonth: "long",
        jsDay: null,
        jsHour: null,
        jsMinute: null);

    /// The year alone: "2026".
    public static readonly DateTextStyle Year = new(
        name: "year",
        includesYear: true,
        month: DateMonthFormat.None,
        includesDay: false,
        includesTime: false,
        jsYear: "numeric",
        jsMonth: null,
        jsDay: null,
        jsHour: null,
        jsMinute: null);

    /// The day of the week's name: "Tuesday".
    public static readonly DateTextStyle Weekday = new(
        name: "weekday",
        includesYear: false,
        month: DateMonthFormat.None,
        includesDay: false,
        includesTime: false,
        jsYear: null,
        jsMonth: null,
        jsDay: null,
        jsHour: null,
        jsMinute: null,
        includesWeekday: true,
        jsWeekday: "long");

    /// The time of day alone, shortened: "4:05 PM".
    public static readonly DateTextStyle Time = new(
        name: "time",
        includesYear: false,
        month: DateMonthFormat.None,
        includesDay: false,
        includesTime: true,
        jsYear: null,
        jsMonth: null,
        jsDay: null,
        jsHour: "numeric",
        jsMinute: "2-digit");

    public static IReadOnlyList<DateTextStyle> All { get; } = [MonthYear, MonthDay, MonthName, Year, Weekday, Time];

    #endregion

    #region Variables

    public string Name { get; }
    public bool IncludesYear { get; }
    public DateMonthFormat Month { get; }
    public bool IncludesDay { get; }
    public bool IncludesTime { get; }

    /// A clock label can be reused at the same local minute on another day.
    public bool IsTimeOnly => this == Time;

    /// Whether the date names its day of the week, in full.
    public bool IncludesWeekday { get; }

    public string? JsYear { get; }
    public string? JsMonth { get; }
    public string? JsDay { get; }
    public string? JsHour { get; }
    public string? JsMinute { get; }
    public string? JsWeekday { get; }

    #endregion

    #region Constructors

    private DateTextStyle(string name, bool includesYear, DateMonthFormat month, bool includesDay, bool includesTime,
        string? jsYear, string? jsMonth, string? jsDay, string? jsHour, string? jsMinute, bool includesWeekday = false,
        string? jsWeekday = null) {
        Name = name;
        IncludesYear = includesYear;
        Month = month;
        IncludesDay = includesDay;
        IncludesTime = includesTime;
        IncludesWeekday = includesWeekday;
        JsYear = jsYear;
        JsMonth = jsMonth;
        JsDay = jsDay;
        JsHour = jsHour;
        JsMinute = jsMinute;
        JsWeekday = jsWeekday;
    }

    #endregion

    #region Actions - Lookup

    /// The date style with `name`, or null when no style carries it.
    public static DateTextStyle? Named(string? name) => All.FirstOrDefault(style => style.Name == name);

    #endregion
}
