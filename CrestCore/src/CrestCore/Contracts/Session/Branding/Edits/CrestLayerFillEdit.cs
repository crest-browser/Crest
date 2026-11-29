namespace CrestCore.Contracts;

/// Paints one crest layer (`Field`, `SecondField`, `Band`, `Emblem`, `Border`, or `Edge`) with `Fill`.
public sealed record CrestLayerFillEdit(CrestLayer Layer, ColorFill Fill) : SpaceLookEdit {
    #region Actions - Applying

    internal override SpaceBranding Edited(SpaceBranding look) => Layer.Setting(look, Fill);

    #endregion
}
