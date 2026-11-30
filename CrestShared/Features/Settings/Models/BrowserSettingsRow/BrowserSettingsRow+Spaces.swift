import Foundation

/// The rows of the Spaces settings page and each Space's page that list
/// themselves. Each Space in the list and in its group is the person's own,
/// with its menu, and Crest Studio's controls change with the step it
/// shows, so search finds those by their section.
extension BrowserSettingsRow {
    // MARK: - Spaces and appearance

    /// The order buttons and New Space under the touch Space list.
    static let spaceOrder = BrowserSettingsRow(name: "spaceOrder", title: "Order")
    static let editSpaceAppearance = BrowserSettingsRow(
        name: "editSpaceAppearance", title: "Name, crest, colors, and background")

    // MARK: - Browsing

    static let spaceSearchProvider = BrowserSettingsRow(name: "spaceSearchProvider", title: "Search with")
    static let spaceSearchSuggestions = BrowserSettingsRow(name: "spaceSearchSuggestions", title: "Search suggestions")
    static let archiveCurrentTabs = BrowserSettingsRow(
        name: "archiveCurrentTabs", title: "Archive current tabs", choices: CurrentTabCleanup.all.map(\.title))
    static let archiveNow = BrowserSettingsRow(name: "archiveNow", title: "Archive Now")

    // MARK: - Autofill and pinned tabs

    static let spacePasswordsAndAutofill = BrowserSettingsRow(
        name: "spacePasswordsAndAutofill", title: "Passwords and Autofill")
    static let separatePinnedTabs = BrowserSettingsRow(name: "separatePinnedTabs", title: "Separate Pinned Tabs")

    // MARK: - Downloads

    /// Drawn only where the shell can ask, which only the Mac's does.
    static let askWhereToSave = BrowserSettingsRow(name: "askWhereToSave", title: "Ask where to save each download")
    static let downloadLocation = BrowserSettingsRow(name: "downloadLocation", title: "Download location")
    static let chooseDownloadFolder = BrowserSettingsRow(name: "chooseDownloadFolder", title: "Choose Folder…")

    /// Returning to the platform's own download folder: the Mac's Downloads,
    /// or Crest's folder in Files.
    static let resetDownloadFolder = BrowserSettingsRow(name: "resetDownloadFolder", title: resetDownloadFolderTitle)

    private static var resetDownloadFolderTitle: LocalizedStringResource {
        #if os(macOS)
            "Use Downloads"
        #else
            "Use Crest Folder"
        #endif
    }

    // MARK: - Deletion

    /// Which Sub-Space leads the group once its primary is deleted.
    static let groupSuccessor = BrowserSettingsRow(name: "groupSuccessor", title: "Keeps the Group")
}
