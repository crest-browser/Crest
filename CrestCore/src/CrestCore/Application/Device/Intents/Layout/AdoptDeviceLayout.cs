using CrestCore.Application;

namespace CrestCore.Contracts;

/// Publishes this device's layout, as a platform starting asks: the one the
/// person customized, or the one today's settings describe.
public sealed record AdoptDeviceLayout : DeviceLayoutIntent {
    #region Actions - Device

    internal override void Apply(Device device, DeviceTurn turn) => turn.Changes.Publish(new DeviceLayoutChanged(device.Layout));

    #endregion
}
