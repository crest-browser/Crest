import Foundation

/// The rows of the General settings page that list themselves.
extension BrowserSettingsRow {
    // MARK: - Default browser and startup

    static let defaultBrowser = BrowserSettingsRow(name: "defaultBrowser", title: "Default browser")
    static let startupBehavior = BrowserSettingsRow(
        name: "startupBehavior", title: "When Crest opens", choices: StartupBehavior.settingsOrder.map(\.title))
    static let startOnNewTab = BrowserSettingsRow(name: "startOnNewTab", title: "Start on new tab")
    static let defaultSpace = BrowserSettingsRow(name: "defaultSpace", title: "Default Space")
    static let allowFloatingSidebar = BrowserSettingsRow(
        name: "allowFloatingSidebar", title: "Allow floating sidebar")

    // MARK: - Translation

    static let offerTranslation = BrowserSettingsRow(name: "offerTranslation", title: "Offer to translate pages")
    static let translateAutomatically = BrowserSettingsRow(
        name: "translateAutomatically", title: "Translate automatically")
    static let refreshTranslationLanguages = BrowserSettingsRow(
        name: "refreshTranslationLanguages", title: "Refresh")
    static let downloadTranslationLanguages = BrowserSettingsRow(
        name: "downloadTranslationLanguages", title: "Download Languages…")
    static let openTranslate = BrowserSettingsRow(name: "openTranslate", title: "Open Translate…")

    // MARK: - Webpages, developer and quitting

    static let checkSpelling = BrowserSettingsRow(name: "checkSpelling", title: "Check spelling")
    static let developerToolbarOnLocalPages = BrowserSettingsRow(
        name: "developerToolbarOnLocalPages", title: "Developer toolbar on local pages")
    static let askBeforeQuitting = BrowserSettingsRow(name: "askBeforeQuitting", title: "Ask before quitting")

    // MARK: - Picture in Picture

    static let pictureInPictureBorder = BrowserSettingsRow(name: "pictureInPictureBorder", title: "Show border")
    static let pictureInPictureSquareCorners = BrowserSettingsRow(
        name: "pictureInPictureSquareCorners", title: "Square corners")
    static let pictureInPictureOnTabSwitch = BrowserSettingsRow(
        name: "pictureInPictureOnTabSwitch", title: "When switching tabs")
    static let pictureInPictureOnAppSwitch = BrowserSettingsRow(
        name: "pictureInPictureOnAppSwitch", title: "When switching apps")
    static let pictureInPictureOnDesktopSwitch = BrowserSettingsRow(
        name: "pictureInPictureOnDesktopSwitch", title: "When leaving Crest’s desktop")
    static let pictureInPictureMutedVideo = BrowserSettingsRow(
        name: "pictureInPictureMutedVideo", title: "Float muted videos")
    static let pictureInPictureRedock = BrowserSettingsRow(
        name: "pictureInPictureRedock", title: "Return video when its tab regains focus")
}
