import Foundation

/// The sections of the General settings page.
///
/// Startup, browsing and the Mac's webpage, video and quitting choices.
extension BrowserSettingsSection {
    static let defaultBrowser = BrowserSettingsSection(
        name: "defaultBrowser", title: "Default browser",
        searchTerms: "default browser make Crest the default check again",
        rows: [.defaultBrowser])
    static let startup = BrowserSettingsSection(
        name: "startup", title: "Startup",
        searchTerms: "startup when Crest opens launch restore start on new tab default Space",
        rows: startupRows)
    static let floatingSidebar = BrowserSettingsSection(
        name: "floatingSidebar", title: "Sidebar",
        searchTerms: "floating sidebar allow allow floating sidebar",
        rows: [.allowFloatingSidebar])
    static let translation = BrowserSettingsSection(
        name: "translation", title: "Translation",
        searchTerms:
            "translate pages automatically languages download offer translation translate to offer to translate pages translate automatically",
        rows: translationRows,
        requiredCapability: .translation
    )
    static let webpages = BrowserSettingsSection(
        name: "webpages", title: "Webpages",
        searchTerms: "spelling spell check check spelling typing text editing",
        rows: [.checkSpelling])
    static let pictureInPicture = BrowserSettingsSection(
        name: "pictureInPicture", title: "Picture in Picture",
        searchTerms: "video floating PiP",
        rows: [
            .pictureInPictureBorder, .pictureInPictureSquareCorners, .pictureInPictureOnTabSwitch,
            .pictureInPictureOnAppSwitch, .pictureInPictureOnDesktopSwitch, .pictureInPictureMutedVideo,
            .pictureInPictureRedock,
        ])
    static let developerToolbar = BrowserSettingsSection(
        name: "developerToolbar", title: "Developer",
        searchTerms: "developer toolbar localhost local pages developer toolbar on local pages",
        rows: [.developerToolbarOnLocalPages])
    static let quitting = BrowserSettingsSection(
        name: "quitting", title: "Quitting",
        searchTerms: "ask before quitting quit confirm",
        rows: [.askBeforeQuitting])

    /// The Mac picks what opens; a phone or tablet only whether a new tab does.
    private static var startupRows: [BrowserSettingsRow] {
        #if os(macOS)
            [.startupBehavior, .defaultSpace]
        #else
            [.startOnNewTab, .defaultSpace]
        #endif
    }

    /// The Mac opens the system's language downloads; a phone or tablet, the
    /// Translate app.
    private static var translationRows: [BrowserSettingsRow] {
        #if os(macOS)
            [.offerTranslation, .translateAutomatically, .refreshTranslationLanguages, .downloadTranslationLanguages]
        #else
            [.offerTranslation, .translateAutomatically, .refreshTranslationLanguages, .openTranslate]
        #endif
    }
}
