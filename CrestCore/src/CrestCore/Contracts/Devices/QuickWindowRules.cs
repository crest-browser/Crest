namespace CrestCore.Contracts;

/// What a platform's Quick Window offers beyond opening: whether the shell
/// remembers where the person left the window on each display,
/// and whether its size follows the display it opens on.
internal sealed class QuickWindowRules {
    #region Variables

    /// Whether a person turns remembering where the window stood on a display
    /// off and on.
    internal bool RemembersPlacement { get; }

    /// Whether a person chooses how much of a display
    /// the window's default size takes.
    internal bool SupportsSizing { get; }

    /// Whether Settings can open a Quick Window,
    /// so a person can try the settings they chose.
    internal bool SupportsSample { get; }

    #endregion

    #region Constructors

    /// Sets the rules for one platform.
    internal QuickWindowRules(
        bool remembersPlacement,
        bool supportsSizing,
        bool supportsSample) {
        RemembersPlacement = remembersPlacement;
        SupportsSizing = supportsSizing;
        SupportsSample = supportsSample;
    }

    #endregion
}
