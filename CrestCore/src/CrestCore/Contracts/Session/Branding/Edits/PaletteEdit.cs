namespace CrestCore.Contracts;

/// Applies a preset `Palette` to the Space's colors and texture, keeping its crest following the Space.
public sealed record PaletteEdit(SpacePalette Palette) : SpaceLookEdit {
    #region Actions - Applying

    internal override SpaceBranding Edited(SpaceBranding look) => Palette.Applying(look);

    #endregion
}
