using CrestCore.Application;

namespace CrestCore.Contracts;

/// How many downloads are ready now and how long to wait before checking
/// again, even if the updater cannot reach the server.
public sealed record FilterUpdateSchedule(int DueCount, int DelayMilliseconds);

/// Follows subscriptions and Super Copy without taking a download lease.
/// Only the updater ready to fetch a list asks for `DueFilterDownloads`.
[RefreshedBy(typeof(FilterListsChanged), typeof(LinkPreferencesChanged))]
public sealed record NextFilterCheck : Query<FilterUpdateSchedule> {
    #region Actions - Answering

    internal override FilterUpdateSchedule Answer(CrestApp app) => app.Filters.Schedule();

    #endregion
}
