namespace CrestCore.Contracts;

/// How first-run setup, the showcase and manual setup open.
internal sealed class SetupRules {
    #region Variables

    /// Whether setup asks which look the Spaces it makes wear, on its way
    /// from the welcome. The core's own rule, which no platform reads.
    internal bool ChoosesLook { get; }

    /// Whether first-run setup holds the launch's first browser window back
    /// until it finishes, as the Mac's does, so that window opens on the tab
    /// the person left rather than their startup choice. The core's own rule,
    /// which no platform reads.
    internal bool HoldsFirstWindow { get; }

    /// Whether setup opened from the app shows over the window it was opened
    /// from, as the Windows interface draws it, rather than in a window or
    /// cover of its own, so its welcome offers Cancel for a rerun. The core's
    /// own rule, which no platform reads.
    internal bool ShowsOverWindow { get; }

    /// Whether a launch that presents the showcase always opens on the Start
    /// Page, as the mobile showcase does, rather than where the launch would.
    /// The core's own rule, which no platform reads.
    internal bool ShowcaseOpensStartPage { get; }

    /// Whether Advanced Settings offers opening setup directly on Spaces
    /// review and customization alongside rerunning onboarding from the start.
    /// The core's own rule, which no platform reads.
    internal bool SupportsManualEntry { get; }

    #endregion

    #region Constructors

    /// Sets the rules for one platform.
    internal SetupRules(
        bool choosesLook,
        bool holdsFirstWindow,
        bool showsOverWindow,
        bool showcaseOpensStartPage,
        bool supportsManualEntry) {
        ChoosesLook = choosesLook;
        HoldsFirstWindow = holdsFirstWindow;
        ShowsOverWindow = showsOverWindow;
        ShowcaseOpensStartPage = showcaseOpensStartPage;
        SupportsManualEntry = supportsManualEntry;
    }

    #endregion
}
