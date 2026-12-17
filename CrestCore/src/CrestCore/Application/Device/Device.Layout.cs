using CrestCore.Contracts;

namespace CrestCore.Application;

/// How this device lays out a window's chrome, which the device store keeps
/// and never syncs.
internal sealed partial class Device {
    #region Variables

    /// The layout the store keeps: the person's own, the revision a reset
    /// left, or one a later build wrote. Null until the device first keeps one.
    private DeviceLayout? keptLayout;

    /// What the store held for each layout item, as the device read it when
    /// it started. It is kept while the device runs, so a layout that gives an
    /// item back after another left it out still saves it whole.
    private readonly DeviceLayoutItems keptLayoutItems = DeviceLayoutItems.None;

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
    /// `expected` and the candidate breaks no rule, its edges as they come and
    /// the rest once it is pruned. Every kept item must be one the device
    /// holds, and nothing else may take a kept item's identity.
    internal void ReviseLayout(ChangeFeed changes, DeviceLayout candidate, long expected) {
        ArgumentNullException.ThrowIfNull(candidate);
        lock (gate) {
            var shown = Editable(expected);
            if ((candidate.EdgeProblem() ?? KeptItemProblem(candidate)) is { } broken) throw new Rejected(new LayoutRefused(broken));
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

    /// The layout `preset` gives this device, its sidebar on the side the
    /// person keeps it, as an editor draws it before it is chosen.
    internal DeviceLayout PresetLayout(LayoutPreset preset) {
        ArgumentNullException.ThrowIfNull(preset);
        lock (gate) {
            var primary = appearance.SidebarOnRight ? LayoutEdge.Trailing : LayoutEdge.Leading;
            return preset.Layout(primary, ShownLayout().Revision);
        }
    }

    /// The first rule `candidate` breaks as an editor proposes it: the same
    /// structural and identity checks a save makes, its edges as they come,
    /// its kept items, and the rest once it is pruned. Whether the layout
    /// takes changes at all, and at which revision, is the save's to say.
    internal LayoutProblem? CheckLayout(DeviceLayout candidate) {
        ArgumentNullException.ThrowIfNull(candidate);
        lock (gate) return candidate.EdgeProblem() ?? KeptItemProblem(candidate) ?? candidate.Pruned().Problem();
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

    /// Whether the layout windows show changed as the settings changed from
    /// `before`: when the person has not customized theirs and today's
    /// settings describe another one, which takes a new revision, so an edit
    /// begun on the old one is refused as outdated. The caller holds the
    /// device lock and saves the device.
    private bool FollowSettingsInLayout(DeviceAppearance before) {
        if (keptLayout is { IsCustomized: true, IsReadOnly: false }) return false;
        if (DeviceLayout.Compatible(before, 0).Regions.SequenceEqual(DeviceLayout.Compatible(appearance, 0).Regions)) return false;
        if (keptLayout is not { IsReadOnly: true } && (keptLayout?.Revision ?? 0) < DeviceLayout.MaximumRevision)
            keptLayout = new(DeviceLayout.CurrentSchema, (keptLayout?.Revision ?? 0) + 1, IsCustomized: false, IsReadOnly: false, []);
        return true;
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
        if (shown.IsReadOnly || shown.Revision >= DeviceLayout.MaximumRevision) throw new Rejected(new LayoutReadOnly());
        if (shown.Revision != expected) throw new Rejected(new LayoutOutdated(shown.Revision));
        return shown;
    }

    /// The first rule `candidate`'s kept items break: one the device does not
    /// hold, or a piece or row that takes a kept item's identity.
    private LayoutProblem? KeptItemProblem(DeviceLayout candidate) {
        foreach (var item in candidate.Regions.SelectMany(region => region.Items.SelectMany(item => item.Descendants())))
            if (item is LayoutKeptItem != keptLayoutItems.Kept.ContainsKey(item.Id)) return LayoutProblem.UnknownKeptItem;
        return null;
    }

    private void KeepLayout(ChangeFeed changes, DeviceLayout kept) {
        keptLayout = kept;
        storage?.EnqueueDevice(Records());
        changes.Publish(new DeviceLayoutChanged(ShownLayout()));
    }

    #endregion
}
