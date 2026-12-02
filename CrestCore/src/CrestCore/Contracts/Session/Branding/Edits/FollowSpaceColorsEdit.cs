namespace CrestCore.Contracts;

/// Makes the Space's crest follow the Space's colors again, clearing any crest-only palette.
public sealed record FollowSpaceColorsEdit : SpaceLookEdit {
    #region Actions - Applying

    internal override SpaceBranding Edited(SpaceBranding look) => look.FollowingSpaceColors();

    #endregion
}
