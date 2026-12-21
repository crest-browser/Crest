using CrestCore.Contracts;

namespace CrestCore.Application;

/// How Crest looks on this device, which the device store keeps and never
/// syncs.
internal sealed partial class Device {
    #region Variables

    private DeviceAppearance appearance = DeviceAppearance.Default;

    internal DeviceAppearance Appearance {
        get {
            lock (gate) return appearance;
        }
    }

    #endregion

    #region Actions - Appearance intents

    /// Runs one appearance intent, publishing what it changed.
    public void Handle(DeviceAppearanceIntent intent, DeviceTurn turn) => intent.Apply(this, turn);

    /// Keeps the appearance `revise` makes of the device's own, every number
    /// held to its range and step, and publishes it when it changed.
    internal void ReviseAppearance(ChangeFeed changes, Func<DeviceAppearance, DeviceAppearance> revise) {
        lock (gate) {
            var revised = revise(appearance).Bounded();
            if (revised.Equals(appearance)) return;
            var before = appearance;
            var shown = ShownLayout();
            appearance = revised;
            // A layout that names no buttons for its address field shows
            // today's, which follow the settings too.
            var layoutChanged = FollowSettingsInLayout(before) || !ShownLayout().Equals(shown);
            storage?.EnqueueDevice(Records());
            changes.Publish(new DeviceAppearanceChanged(appearance));
            if (layoutChanged) changes.Publish(LayoutChange());
        }
    }

    /// Carries the appearance `legacy` holds in place of the device's own,
    /// once, its numbers held to their ranges, and notes it as carried, held
    /// or not. The appearance and its marker are saved together, so a launch
    /// that could not save them carries it again. A device that keeps no file
    /// carries nothing.
    internal void Adopt(AdoptDeviceAppearance legacy) {
        lock (gate) {
            if (storage is not { } target || !adopted.Add(DeviceAdoption.DeviceAppearance)) return;
            if (legacy.Legacy is { } carried) {
                var before = appearance;
                appearance = carried.Bounded();
                FollowSettingsInLayout(before);
            }
            target.EnqueueDevice(Records());
        }
    }

    #endregion
}
