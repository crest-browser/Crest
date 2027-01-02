using CrestCore.Application;

namespace CrestCore.Contracts;

/// Sync starts on this device, on when the person keeps it on in the device
/// store, through `Engine`, or null when this build can reach no cloud at all.
public sealed record ConfigureCloudSync(SyncEngine? Engine) : CloudSyncControlIntent {
    #region Actions - Sync

    internal override List<CloudSyncStep> Steps(CloudSyncControl control) {
        control.IsEnabled = control.Transport.Device.SyncsWithICloud;
        control.Engine = Engine;
        control.Rest();
        return [];
    }

    #endregion
}
