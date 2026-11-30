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
    /// column joins, leaves or moves; where false they return to equal widths,
    /// as the Mac and iPad draw them until they adopt the rule. The core's own
    /// rule, which no platform reads.
    internal bool KeepsSplitProportions { get; }

    #endregion

    #region Constructors

    /// Sets the rules for one platform.
    internal TabRules(
        bool supportsSeparatePinnedTabClose,
        bool supportsFaviconReturnToSavedUrl,
        bool supportsSplitFocusFollowingPointer,
        bool supportsRecentTabSwitcher,
        bool keepsSplitProportions) {
        SupportsSeparatePinnedTabClose = supportsSeparatePinnedTabClose;
        SupportsFaviconReturnToSavedUrl = supportsFaviconReturnToSavedUrl;
        SupportsSplitFocusFollowingPointer = supportsSplitFocusFollowingPointer;
        SupportsRecentTabSwitcher = supportsRecentTabSwitcher;
        KeepsSplitProportions = keepsSplitProportions;
    }

    #endregion
}
