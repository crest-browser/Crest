namespace CrestCore.Contracts;

/// Finishes the Space's crest with `Finish`, setting its surface and shadow together.
public sealed record CrestFinishEdit(CrestFinishChoice Finish) : SpaceLookEdit {
    #region Actions - Applying

    internal override SpaceBranding Edited(SpaceBranding look) =>
        look with { Crest = Finish.Applying(look.Crest), HasCustomAppearance = true };

    #endregion
}
