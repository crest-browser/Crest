using CrestCore.Application;

namespace CrestCore.Contracts;

/// Keeps `Layout` as this device's layout, customized from now on, as a
/// change Undo takes back, when the device still holds `ExpectedRevision`:
/// a whole layout, as a starting layout gives one. An editor makes its
/// changes through `ChangeDeviceLayout`. Empty rows are dropped, bars sized to their rows and empty
/// sides closed before the whole layout is checked; nothing placed is lost.
/// Refused with `LayoutOutdated` when the layout changed since the editor read
/// it, `LayoutRefused` when it breaks a rule, and `LayoutReadOnly` when a
/// later build wrote it.
public sealed record ReviseDeviceLayout(DeviceLayout Layout, long ExpectedRevision) : DeviceLayoutIntent {
    #region Actions - Device

    internal override void Apply(Device device, DeviceTurn turn) => device.ReviseLayout(turn.Changes, Layout, ExpectedRevision);

    #endregion
}
