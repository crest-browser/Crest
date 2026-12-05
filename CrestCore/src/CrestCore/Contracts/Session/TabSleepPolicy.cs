namespace CrestCore.Contracts;

/// How long a tab may stay off screen before Crest puts it to sleep, freeing
/// its page's memory while the tab keeps its place and history. A sleeping
/// tab loads again when it is shown.
///
/// The stored preferences spell a choice as its `Name`, so a name never
/// changes. A choice travels as its index in `All`, so `All` is append-only.
public sealed class TabSleepPolicy {
    #region Static Variables

    public static readonly TabSleepPolicy Never = new(name: "never", title: "Never", idle: null);
    public static readonly TabSleepPolicy After15Minutes = new(name: "after15Minutes", title: "After 15 Minutes",
        idle: TimeSpan.FromMinutes(15));
    public static readonly TabSleepPolicy After30Minutes = new(name: "after30Minutes", title: "After 30 Minutes",
        idle: TimeSpan.FromMinutes(30));
    public static readonly TabSleepPolicy After1Hour = new(name: "after1Hour", title: "After 1 Hour",
        idle: TimeSpan.FromHours(1));
    public static readonly TabSleepPolicy After2Hours = new(name: "after2Hours", title: "After 2 Hours",
        idle: TimeSpan.FromHours(2));
    public static readonly TabSleepPolicy After6Hours = new(name: "after6Hours", title: "After 6 Hours",
        idle: TimeSpan.FromHours(6));
    public static readonly TabSleepPolicy After12Hours = new(name: "after12Hours", title: "After 12 Hours",
        idle: TimeSpan.FromHours(12));

    /// The choices, in the order the settings offer them.
    public static IReadOnlyList<TabSleepPolicy> All { get; } =
        [Never, After15Minutes, After30Minutes, After1Hour, After2Hours, After6Hours, After12Hours];

    #endregion

    #region Variables

    public string Name { get; }

    /// What the settings call the choice.
    [Localized]
    public string Title { get; }

    /// How long a tab stays off screen before it sleeps; null never sleeps one.
    public TimeSpan? Idle { get; }

    #endregion

    #region Constructors

    private TabSleepPolicy(string name, string title, TimeSpan? idle) {
        Name = name;
        Title = title;
        Idle = idle;
    }

    #endregion

    #region Actions - Lookup

    public static TabSleepPolicy? Named(string? name) => All.FirstOrDefault(policy => policy.Name == name);

    /// Whether a page off screen since `hiddenSince` has slept long enough by `now`.
    internal bool Sleeps(DateTimeOffset hiddenSince, DateTimeOffset now) => Idle is { } idle && now - hiddenSince >= idle;

    #endregion
}
