using CrestCore.Application;

namespace CrestCore.Contracts;

/// Sync now, for `Occasion`, when that is worth it: the running transport
/// fetches and sends, or sync starts when none runs.
public sealed record RequestCloudSync(CloudSyncOccasion Occasion) : CloudSyncControlIntent {
    #region Actions - Sync

    internal override List<CloudSyncStep> Steps(CloudSyncControl control) => Occasion.IsWorthIt(control) ? control.SyncNow() : [];

    #endregion
}
