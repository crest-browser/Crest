import Foundation

/// The rows of the General settings page that list themselves.
extension BrowserSettingsRow {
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
