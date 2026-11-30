import Foundation

/// The rows of the Extensions settings page that list themselves. Each
/// installed extension is the person's own, so search finds it by its
/// section.
extension BrowserSettingsRow {
    static let extensionsSpace = BrowserSettingsRow(name: "extensionsSpace", title: "Space")
    static let openChromeWebStore = BrowserSettingsRow(name: "openChromeWebStore", title: "Open Chrome Web Store")
    static let chromiumExtensionManager = BrowserSettingsRow(
        name: "chromiumExtensionManager", title: "Chromium Extension Manager")
    static let extensionShortcuts = BrowserSettingsRow(name: "extensionShortcuts", title: "Shortcuts…")
}
