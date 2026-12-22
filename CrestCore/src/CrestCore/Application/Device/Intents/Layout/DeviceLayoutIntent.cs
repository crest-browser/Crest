using CrestCore.Application;

namespace CrestCore.Contracts;

/// A change to how this device lays out a window's chrome, or a platform
/// starting that asks for the layout. The device store keeps it and never
/// syncs it.
public abstract record DeviceLayoutIntent : Intent {
    #region Abstract Methods

    /// Runs the intent on the device, publishing what it changed to the
    /// turn's changes.
    internal abstract void Apply(Device device, DeviceTurn turn);

    #endregion

    #region Actions - Routing

    internal sealed override IReadOnlyList<Change> Route(CrestApp app) =>
        app.Turn(changes => app.Device.Handle(this, app.DeviceTurn(changes)));

    #endregion
}
