namespace CrestCore.Contracts;

/// Which controls the platform offers for the look of Crest.
internal sealed class AppearanceRules {
    #region Variables

    /// Whether Appearance offers the window choices only the desktop has:
    /// light or dark, dimming Space colors in dark, and the hidden sidebar's
    /// hover area, delay, slide time and full-screen hover. The Mac adds them
    /// in CrestMac's BrowserPlatformAppearanceSettingsSection.swift:37-52;
    /// iPhone and iPad add only Space page motion in CrestMobile's
    /// BrowserPlatformAppearanceSettingsSection.swift:14-17. Windows reads
    /// each in WindowAppearance.svelte.ts:32-45 and SidebarSlot.svelte:259,
    /// 283 and 664. The core's own rule, which no platform reads.
    internal bool OffersDesktopWindowChoices { get; }

    /// Whether the desktop address field can offer a button that copies its address.
    internal bool OffersCopyUrlButton { get; }

    /// Whether the person chooses the app's icon from Crest's and the houses',
    /// as the Mac does for the Dock (CrestMac's
    /// BrowserPlatformAppIconSettingsSection.swift:13-27) and iPhone and iPad
    /// for the Home Screen (CrestMobile's BrowserPlatformAppIconSettingsSection
    /// .swift). Windows has no icon to change. The core's own rule, which no
    /// platform reads.
    internal bool ChangesAppIcon { get; }

    #endregion

    #region Constructors

    /// Sets the rules for one platform.
    internal AppearanceRules(
        bool offersDesktopWindowChoices,
        bool offersCopyUrlButton,
        bool changesAppIcon) {
        OffersDesktopWindowChoices = offersDesktopWindowChoices;
        OffersCopyUrlButton = offersCopyUrlButton;
        ChangesAppIcon = changesAppIcon;
    }

    #endregion
}
