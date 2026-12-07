using CrestCore.Application;

namespace CrestCore.Contracts;

/// Puts every Look and Feel group back as a device starts with it, as Look
/// and Feel's Reset All does. Peek, picture in picture, the floating sidebar,
/// the Space manager's speed and the Library's layout, which other settings
/// and the Library offer, keep the person's choices.
public sealed record ResetDeviceAppearance() : DeviceAppearanceIntent {
    #region Actions - Device

    internal override void Apply(Device device, DeviceTurn turn) =>
        device.ReviseAppearance(turn.Changes,
            appearance => LookAndFeelGroup.All.Aggregate(appearance, (restored, group) => group.Restoring(restored)));

    #endregion
}
