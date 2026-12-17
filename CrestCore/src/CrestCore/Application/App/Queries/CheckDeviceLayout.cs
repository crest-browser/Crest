using CrestCore.Application;

namespace CrestCore.Contracts;

/// Whether `Layout` may be kept as this device's layout once its empty rows
/// are dropped: the first rule it breaks, or none. Nothing changes, so an
/// editor asks while a piece is dragged, before it offers a drop.
public sealed record CheckDeviceLayout(DeviceLayout Layout) : Query<LayoutCheck> {
    #region Actions - Answering

    internal override LayoutCheck Answer(CrestApp app) => new(app.Device.CheckLayout(Layout));

    #endregion
}
