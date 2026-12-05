namespace CrestCore.Contracts;

/// Which tab actions and split view behaviors the platform supports.
internal sealed class TabRules {
    #region Variables

    /// Whether a person chooses where a closed pinned tab opens apart from a
    /// closed saved tab. The core's own rule, which no platform reads.
    internal bool SupportsSeparatePinnedTabClose { get; }

    /// Whether clicking a saved tab's favicon can return it to its saved URL.
    /// The core's own rule, which no platform reads.
    internal bool SupportsFaviconReturnToSavedUrl { get; }

    /// Whether the page of a Split View the pointer moves over can take the
    /// focus. The core's own rule, which no platform reads.
    internal bool SupportsSplitFocusFollowingPointer { get; }

    /// Whether holding a Most Recent Tab shortcut can show the recent tabs to
    /// switch between. The core's own rule, which no platform reads.
    internal bool SupportsRecentTabSwitcher { get; }

    /// Whether a Split View's resized columns keep their proportions when a
    /// column joins, leaves or moves. The core's own rule, which no platform reads.
    internal bool KeepsSplitProportions { get; }

    /// Whether the core prepares dismissals for a shell that sends them directly.
    internal bool PreparesTabDismissal { get; }

    /// Whether the core releases explicitly unloaded and archived tab pages
    /// and keeps the state the engine returns for them.
    internal bool ManagesTabPageResidency { get; }

    /// Whether the shell asks the core regularly to put tabs left off screen
    /// to sleep, as the person's `TabSleepPolicy` says.
    internal bool SleepsInactiveTabs { get; }

    #endregion

    #region Constructors

    /// Sets the rules for one platform.
    internal TabRules(
        bool supportsSeparatePinnedTabClose,
        bool supportsFaviconReturnToSavedUrl,
        bool supportsSplitFocusFollowingPointer,
        bool supportsRecentTabSwitcher,
        bool keepsSplitProportions,
        bool preparesTabDismissal,
        bool managesTabPageResidency,
        bool sleepsInactiveTabs) {
        SupportsSeparatePinnedTabClose = supportsSeparatePinnedTabClose;
        SupportsFaviconReturnToSavedUrl = supportsFaviconReturnToSavedUrl;
        SupportsSplitFocusFollowingPointer = supportsSplitFocusFollowingPointer;
        SupportsRecentTabSwitcher = supportsRecentTabSwitcher;
        KeepsSplitProportions = keepsSplitProportions;
        PreparesTabDismissal = preparesTabDismissal;
        ManagesTabPageResidency = managesTabPageResidency;
        SleepsInactiveTabs = sleepsInactiveTabs;
    }

    #endregion
}
