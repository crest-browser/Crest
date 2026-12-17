using CrestCore.Application;

namespace CrestCore.Contracts;

/// The layout `Preset` would give this device, its sidebar on the side the
/// person keeps it. Nothing changes, so an editor draws each preset with it.
public sealed record PresetDeviceLayout(LayoutPreset Preset) : Query<DeviceLayout> {
    #region Actions - Answering

    internal override DeviceLayout Answer(CrestApp app) => app.Device.PresetLayout(Preset);

    #endregion
}
