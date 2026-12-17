using CrestCore.Contracts;

namespace CrestCore.Application;

/// How this device lays out a window's chrome, which the device store keeps
/// and never syncs.
internal sealed partial class Device {
    #region Variables

    /// The layout the store keeps: the person's own, the revision a reset
    /// left, or one a later build wrote. Null until the device first keeps one.
    private DeviceLayout? keptLayout;

    /// The layout windows show: the person's own, or until they customize it,
    /// the one today's settings describe, at the revision the device holds.
    internal DeviceLayout Layout {
        get {
            lock (gate) return ShownLayout();
        }
    }

    #endregion

    #region Actions - Layout intents

    /// Runs one layout intent, publishing what it changed.
    public void Handle(DeviceLayoutIntent intent, DeviceTurn turn) => intent.Apply(this, turn);

    /// Keeps `candidate` as the person's layout when the device holds
    /// `expected` and the pruned candidate breaks no rule.
    internal void ReviseLayout(ChangeFeed changes, DeviceLayout candidate, long expected) {
        ArgumentNullException.ThrowIfNull(candidate);
        lock (gate) {
            var shown = Editable(expected);
            var revised = candidate.Pruned() with {
                Schema = DeviceLayout.CurrentSchema,
                Revision = shown.Revision + 1,
                IsCustomized = true,
                IsReadOnly = false
            };
            if (revised.Problem() is { } problem) throw new Rejected(new LayoutRefused(problem));
            if (shown.IsCustomized && revised with { Revision = shown.Revision } == shown) return;
            KeepLayout(changes, revised);
        }
    }

    /// Keeps `preset`'s layout as the person's, its sidebar on the side they
    /// keep it, when the device holds `expected`.
    internal void ApplyLayoutPreset(ChangeFeed changes, LayoutPreset preset, long expected) {
        ArgumentNullException.ThrowIfNull(preset);
        lock (gate) {
            var primary = appearance.SidebarOnRight ? LayoutEdge.Trailing : LayoutEdge.Leading;
            ReviseLayout(changes, preset.Layout(primary, expected), expected);
        }
    }

    /// Returns the layout to the one today's settings describe, when the
    /// device holds `expected`.
    internal void ResetLayout(ChangeFeed changes, long expected) {
        lock (gate) {
            var shown = Editable(expected);
            if (!shown.IsCustomized) return;
            KeepLayout(changes, new(DeviceLayout.CurrentSchema, shown.Revision + 1, IsCustomized: false, IsReadOnly: false, []));
        }
    }

    /// Publishes the layout today's settings describe when the person has not
    /// customized theirs, as their settings just changed. The caller holds the
    /// device lock.
    private void FollowSettingsInLayout(ChangeFeed changes) {
        var shown = ShownLayout();
        if (!shown.IsCustomized) changes.Publish(new DeviceLayoutChanged(shown));
    }

    #endregion

    #region Actions - Support

    /// The layout windows show. The caller holds the device lock.
    private DeviceLayout ShownLayout() {
        if (keptLayout is { IsCustomized: true, IsReadOnly: false } customized) return customized;
        return DeviceLayout.Compatible(appearance, keptLayout?.Revision ?? 0) with { IsReadOnly = keptLayout?.IsReadOnly ?? false };
    }

    /// The shown layout, which `expected` must name and this build may change.
    private DeviceLayout Editable(long expected) {
        var shown = ShownLayout();
        if (shown.IsReadOnly) throw new Rejected(new LayoutReadOnly());
        if (shown.Revision != expected) throw new Rejected(new LayoutOutdated(shown.Revision));
        return shown;
    }

    private void KeepLayout(ChangeFeed changes, DeviceLayout kept) {
        keptLayout = kept;
        storage?.EnqueueDevice(Records());
        changes.Publish(new DeviceLayoutChanged(ShownLayout()));
    }

    #endregion
}
