namespace CrestCore.Contracts;

/// Which controls the platform offers for the look of Crest.
internal sealed class AppearanceRules {
    #region Variables

    /// Whether Appearance offers the window choices only the desktop has: light
    /// or dark, dimming Space colors in dark, and the hidden sidebar's hover
    /// area, delay, slide time and full-screen hover.
    internal bool OffersDesktopWindowChoices { get; }

    /// Whether the desktop address field can offer a button that copies its address.
    internal bool OffersCopyUrlButton { get; }

    /// Whether the person chooses the app's icon from Crest's and the houses',
    /// as the Mac does for the Dock and iPhone and iPad for the Home Screen.
    /// Windows has no icon to change.
    internal bool ChangesAppIcon { get; }

    /// Whether Appearance offers Left-handed layout, which moves the buttons
    /// a thumb reaches on iPhone and iPad to the left: the page's bar, the
    /// address bar's buttons, the tab list's bar and Site Controls' Space
    /// picker (CrestShared's BrowserLeftHandedArea.swift). The Mac and
    /// Windows are worked with a pointer and have no such bars. The core's
    /// own rule, which no platform reads.
    internal bool OffersLeftHandedLayout { get; }

    #endregion

    #region Constructors

    /// Sets the rules for one platform.
    internal AppearanceRules(
        bool offersDesktopWindowChoices,
        bool offersCopyUrlButton,
        bool changesAppIcon,
        bool offersLeftHandedLayout) {
        OffersDesktopWindowChoices = offersDesktopWindowChoices;
        OffersCopyUrlButton = offersCopyUrlButton;
        ChangesAppIcon = changesAppIcon;
        OffersLeftHandedLayout = offersLeftHandedLayout;
    }

    #endregion
}
