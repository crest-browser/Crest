using CrestCore.Application;

namespace CrestCore.Contracts;

/// This device staged local changes for the transport to upload.
public sealed record NotifyCloudLocalChanges : CloudSyncControlIntent {
    #region Actions - Sync

    /// A live transport that no conflict holds hears of them, and one that
    /// never sends by itself syncs.
    internal override List<CloudSyncStep> Steps(CloudSyncControl control) {
        if (!control.IsEnabled || control.Conflict is not null || !control.IsTransportLive) return [];
        return control.Engine is { ChoosesItsMoment: false } ? control.SyncNow() : [control.Step(CloudSyncStepKind.NotifyTransport)];
    }

    #endregion
}
