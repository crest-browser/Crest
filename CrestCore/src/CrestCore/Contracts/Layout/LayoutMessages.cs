namespace CrestCore.Contracts;

#region Records

/// The kinds of button an address field may still take, in the editor's
/// order.
public sealed record FieldButtonOffers(IReadOnlyList<LayoutPieceKind> Kinds);

/// What the device's layout history holds: whether there is a change to
/// take back, and one taken back to make again; and whether the layout is
/// any but the default, which a reset goes back to.
public sealed record LayoutHistory(bool CanUndo, bool CanRedo, bool CanReset) {
    public static readonly LayoutHistory None = new(CanUndo: false, CanRedo: false, CanReset: false);
}

#endregion

#region Changes

/// This device's layout changed, or a platform starting asked for it, with
/// what its history now holds. Until the person customizes it, it follows
/// today's settings, so it changes with them too.
public sealed record DeviceLayoutChanged(DeviceLayout Layout, LayoutHistory History) : Change;

#endregion

#region Rejections

/// The layout breaks a rule, which `Problem` names.
public sealed record LayoutRefused(LayoutProblem Problem) : Rejection;

/// The layout changed since the editor read it: `Revision` is the one the
/// device holds now. The editor reads it again before changing anything.
public sealed record LayoutOutdated(long Revision) : Rejection;

/// A later build wrote this device's layout, so this build shows it as
/// today's settings describe and never changes it.
public sealed record LayoutReadOnly : Rejection {
    #region Variables

    /// What the person is told.
    [Localized]
    public string Message => "A newer version of Crest made this layout. Open it there to change it.";

    #endregion
}

#endregion

/// A preset an editor offers: the layout it gives this device, and whether
/// the shown layout already arranges the same pieces alike.
public sealed record LayoutPresetOffer(LayoutPreset Preset, DeviceLayout Layout, bool IsCurrent);

/// The presets an editor offers, in order.
public sealed record LayoutPresetOffers(IReadOnlyList<LayoutPresetOffer> Presets);
