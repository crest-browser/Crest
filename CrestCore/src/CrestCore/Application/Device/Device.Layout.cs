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

    /// The changes made to the layout while the app runs, which Undo takes
    /// back and Redo makes again.
    private readonly DeviceLayoutHistory layoutHistory = new();

    /// The layout windows show: the person's own, or until they customize it,
    /// the one today's settings describe, at the revision the device holds.
    internal DeviceLayout Layout {
        get {
            lock (gate) return ShownLayout();
        }
    }

    /// The layout windows show and what its history holds, as a platform
    /// starting asks for them.
    internal DeviceLayoutChanged LayoutChanged {
        get {
            lock (gate) return LayoutChange();
        }
    }

    #endregion

    #region Actions - Layout intents

    /// Runs one layout intent, publishing what it changed: the layout, then
    /// each window that would enter a Space on another tab, now that the
    /// Space's title came or went, or has another room for pinned tabs.
    public void Handle(DeviceLayoutIntent intent, CoreTurn turn) {
        intent.Apply(this, turn);
        PublishWindows(turn.Changes);
    }

    /// Keeps `candidate` as the person's layout when the device holds
    /// `expected` and the candidate breaks no rule, its edges as they come and
    /// the rest once it is pruned. Every kept item must be one the device
    /// holds, and nothing else may take a kept item's identity.
    internal void ReviseLayout(ChangeFeed changes, DeviceLayout candidate, long expected) {
        ArgumentNullException.ThrowIfNull(candidate);
        lock (gate) Revise(changes, candidate, Editable(expected));
    }

    /// Makes `edit` to the layout windows show, where `facts` say what the
    /// platform knows, and keeps what it leaves as the person's layout, when
    /// the device holds `expected` and the result breaks no rule. An edit
    /// that changes nothing keeps nothing.
    internal void ChangeLayout(ChangeFeed changes, LayoutEdit edit, LayoutEditFacts facts, long expected) {
        ArgumentNullException.ThrowIfNull(edit);
        ArgumentNullException.ThrowIfNull(facts);
        lock (gate) {
            var shown = Editable(expected);
            var edited = edit.Applied(shown, facts, CheckLayout);
            if (!edited.Equals(shown)) Revise(changes, edited, shown);
        }
    }

    /// Takes back the last change to the layout, when the device holds
    /// `expected`: the person's own layout as it stood, or the one today's
    /// settings describe where it followed them, with the sidebar on the
    /// side it stood on.
    internal void UndoLayout(ChangeFeed changes, long expected) {
        lock (gate) {
            var shown = Editable(expected);
            if (layoutHistory.Undo(Standing(shown)) is { } previous) Restore(changes, previous);
        }
    }

    /// Makes the last change Undo took back again, when the device holds
    /// `expected`.
    internal void RedoLayout(ChangeFeed changes, long expected) {
        lock (gate) {
            var shown = Editable(expected);
            if (layoutHistory.Redo(Standing(shown)) is { } next) Restore(changes, next);
        }
    }

    /// Turns the layout round, when the device holds `expected`, as one
    /// change Undo takes back: the sidebar moves to the window's other side,
    /// where new layouts and presets then put it too, and the person's own
    /// layout turns with it, each side crossing the window with its corners.
    internal void MirrorLayout(ChangeFeed changes, long expected) {
        lock (gate) {
            var shown = Editable(expected);
            var mirrored = shown.IsCustomized ? Revised(shown.Mirrored(), shown) : null;
            layoutHistory.Record(Standing(shown));
            if (mirrored is not null) KeepLayout(changes, mirrored);
            ReviseAppearance(changes, appearance => appearance with { SidebarOnRight = !appearance.SidebarOnRight });
        }
    }

    /// Keeps `preset`'s layout as the person's, its sidebar on the side they
    /// keep it, when the device holds `expected`.
    internal void ApplyLayoutPreset(ChangeFeed changes, LayoutPreset preset, long expected) {
        ArgumentNullException.ThrowIfNull(preset);
        lock (gate) {
            var primary = appearance.SidebarOnRight ? LayoutEdge.Trailing : LayoutEdge.Leading;
            ReviseLayout(changes, preset.Layout(primary, expected, ShownLayout(), Platform.WindowButtons), expected);
        }
    }

    /// Every preset as it would lay this device out, its sidebar on the side
    /// the person keeps it, and which the shown layout already is.
    internal LayoutPresetOffers PresetOffers {
        get {
            lock (gate) {
                var primary = appearance.SidebarOnRight ? LayoutEdge.Trailing : LayoutEdge.Leading;
                var shown = ShownLayout();
                return new([.. LayoutPreset.All.Select(preset => {
                    var layout = preset.Layout(primary, shown.Revision, shown, Platform.WindowButtons).NamingHolds(appearance.Address.ShowsCopyUrlButton);
                    return new LayoutPresetOffer(preset, layout, layout.ArrangesAlike(shown));
                })]);
            }
        }
    }

    /// The first rule `candidate` breaks as an editor proposes it: the same
    /// structural and identity checks a save makes, its edges as they come,
    /// its kept items, and the rest once it is pruned. Whether the layout
    /// takes changes at all, and at which revision, is the save's to say.
    internal LayoutProblem? CheckLayout(DeviceLayout candidate) {
        ArgumentNullException.ThrowIfNull(candidate);
        lock (gate) return candidate.EdgeProblem() ?? KeptItemProblem(candidate) ?? candidate.Pruned().Problem(Platform.WindowButtons);
    }

    /// Returns the layout to the default, the sidebar staying on its side,
    /// when the device holds `expected`. A person who kept the address bar on
    /// top before there was a layout to choose goes back to the default too.
    internal void ResetLayout(ChangeFeed changes, long expected) {
        lock (gate) {
            var shown = Editable(expected);
            if (!CanResetLayout) return;
            layoutHistory.Record(Standing(shown));
            KeepLayout(changes, Following(shown.Revision + 1));
            ReviseAppearance(changes, appearance => appearance with { AddressBarPlacement = AddressBarPlacement.Sidebar });
        }
    }

    /// Whether the layout is any but the default.
    private bool CanResetLayout => ShownLayout().IsCustomized || appearance.AddressBarPlacement != AddressBarPlacement.Sidebar;

    /// Whether the layout windows show changed as the settings changed from
    /// `before`: when the person has not customized theirs and today's
    /// settings describe another one, which takes a new revision, so an edit
    /// begun on the old one is refused as outdated. The caller holds the
    /// device lock and saves the device.
    private bool FollowSettingsInLayout(DeviceAppearance before) {
        if (keptLayout is { IsCustomized: true, IsReadOnly: false }) return false;
        if (Described(before).Regions.SequenceEqual(Described(appearance).Regions)) return false;
        if (keptLayout is not { IsReadOnly: true } && (keptLayout?.Revision ?? 0) < DeviceLayout.MaximumRevision)
            keptLayout = Following((keptLayout?.Revision ?? 0) + 1);
        return true;
    }

    #endregion

    #region Actions - Support

    /// `space` as the layout draws its sidebar; see `SpaceState.Drawn`.
    internal SpaceState Drawn(SpaceState space) {
        if (space.Settings.IsSavedTabsExpanded) return space;
        lock (gate) return space.Drawn(ShownLayout());
    }

    /// `session` with each Space as the layout draws its sidebar, which a
    /// window reads to choose the tab it enters a Space on.
    internal SessionState Drawn(SessionState session) {
        if (session.Spaces.All(space => space.Settings.IsSavedTabsExpanded)) return session;
        var layout = Layout;
        return layout.ShowsSpaceTitle ? session : session with { Spaces = [.. session.Spaces.Select(space => space.Drawn(layout))] };
    }

    /// The layout windows show, each address field naming the buttons it
    /// holds. The caller holds the device lock.
    private DeviceLayout ShownLayout() {
        var shown = keptLayout is { IsCustomized: true, IsReadOnly: false } customized
            ? customized
            : DeviceLayout.Compatible(appearance, keptLayout?.Revision ?? 0, Platform.WindowButtons) with { IsReadOnly = keptLayout?.IsReadOnly ?? false };
        return shown.NamingHolds(appearance.Address.ShowsCopyUrlButton);
    }

    /// The layout `described` settings describe, its fields naming the
    /// buttons they hold.
    private DeviceLayout Described(DeviceAppearance described) =>
        DeviceLayout.Compatible(described, 0, Platform.WindowButtons).NamingHolds(described.Address.ShowsCopyUrlButton);

    /// A layout that follows today's settings, at `revision`.
    private static DeviceLayout Following(long revision) =>
        new(DeviceLayout.CurrentSchema, revision, IsCustomized: false, IsReadOnly: false, [], []);

    /// Keeps `candidate` as the person's layout in place of `shown`, as a
    /// change Undo takes back, when it breaks no rule and changes something.
    /// The caller holds the device lock.
    private void Revise(ChangeFeed changes, DeviceLayout candidate, DeviceLayout shown) {
        if (Revised(candidate, shown) is not { } revised) return;
        layoutHistory.Record(Standing(shown));
        KeepLayout(changes, revised);
    }

    /// `candidate` as the person's layout to keep in place of `shown`, or
    /// null where it keeps the layout as it is. It must break no rule: its
    /// edges as they come and the rest once it is pruned, and every kept
    /// item must be one the device holds. The caller holds the device lock.
    private DeviceLayout? Revised(DeviceLayout candidate, DeviceLayout shown) {
        if ((candidate.EdgeProblem() ?? KeptItemProblem(candidate)) is { } broken) throw new Rejected(new LayoutRefused(broken));
        var revised = candidate.Pruned() with {
            Schema = DeviceLayout.CurrentSchema,
            Revision = shown.Revision + 1,
            IsCustomized = true,
            IsReadOnly = false
        };
        if (revised.Problem(Platform.WindowButtons) is { } problem) throw new Rejected(new LayoutRefused(problem));
        return shown.IsCustomized && revised with { Revision = shown.Revision } == shown ? null : revised;
    }

    /// Puts the layout back as `step` says it stood, from the history: the
    /// settings an untouched one follows, then the person's own layout as it
    /// stood, or none where it followed them. The caller holds the device
    /// lock.
    private void Restore(ChangeFeed changes, DeviceLayoutHistory.Step step) {
        ReviseAppearance(changes, appearance => appearance with {
            SidebarOnRight = step.SidebarOnRight,
            AddressBarPlacement = step.AddressBarPlacement
        });
        var revision = ShownLayout().Revision + 1;
        KeepLayout(changes, step.Layout.IsCustomized ? step.Layout with { Revision = revision, IsReadOnly = false } : Following(revision));
    }

    /// The shown layout, which `expected` must name and this build may change.
    private DeviceLayout Editable(long expected) {
        var shown = ShownLayout();
        if (shown.IsReadOnly || shown.Revision >= DeviceLayout.MaximumRevision) throw new Rejected(new LayoutReadOnly());
        if (shown.Revision != expected) throw new Rejected(new LayoutOutdated(shown.Revision));
        return shown;
    }

    /// The first rule `candidate`'s kept items break: one the device does not
    /// hold, a piece or row that takes a kept item's identity, or a button of a
    /// later build's command the device holds nothing for.
    private LayoutProblem? KeptItemProblem(DeviceLayout candidate) {
        foreach (var item in candidate.Descendants())
            if (item is LayoutKeptItem != keptLayoutItems.Kept.ContainsKey(item.Id)
                || (item is LayoutPiece { Actions: { } actions }
                    && actions.Cells.Any(cell => cell.Command is null && !keptLayoutItems.Records.ContainsKey(cell.Id))))
                return LayoutProblem.UnknownKeptItem;
        return null;
    }

    private void KeepLayout(ChangeFeed changes, DeviceLayout kept) {
        keptLayout = kept;
        storage?.EnqueueDevice(Records());
        changes.Publish(LayoutChange());
    }

    /// The layout windows show and what its history holds. The caller holds
    /// the device lock.
    private DeviceLayoutChanged LayoutChange() =>
        new(ShownLayout(), new(layoutHistory.CanUndo, layoutHistory.CanRedo, CanResetLayout));

    /// How `shown` stands now, for the history to put back.
    private DeviceLayoutHistory.Step Standing(DeviceLayout shown) => new(shown, appearance.SidebarOnRight, appearance.AddressBarPlacement);

    #endregion
}
