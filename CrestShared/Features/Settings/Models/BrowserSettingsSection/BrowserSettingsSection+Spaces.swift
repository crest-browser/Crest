import Foundation

/// The sections of the Spaces settings page and its Space pages.
///
/// A Space's appearance, browsing, downloads and deletion, and the touch Space list.
extension BrowserSettingsSection {
    static let crestStudio = BrowserSettingsSection(
        name: "crestStudio", title: "Crest Studio",
        searchTerms:
            "Crest Studio name icon emblem colors theme banner background sidebar pattern gradient accent profile identity intensity text color light dark automatic preview"
    )
    static let spaceList = BrowserSettingsSection(
        name: "spaceList", title: "Spaces",
        searchTerms: "Spaces order reorder add Sub-Space",
        rows: [.spaceOrder])
    static let spaceGroup = BrowserSettingsSection(
        name: "spaceGroup", title: "Group",
        searchTerms: "group crests Sub-Space")
    static let spaceCustomization = BrowserSettingsSection(
        name: "spaceCustomization", title: "Appearance",
        searchTerms: "name crest colors background appearance",
        rows: [.editSpaceAppearance])
    static let spaceBrowsing = BrowserSettingsSection(
        name: "spaceBrowsing", title: "Browsing",
        searchTerms: "search engine suggestions archive tabs cleanup archive now search with isolation independence",
        rows: [.spaceSearchProvider, .spaceSearchSuggestions, .archiveCurrentTabs, .archiveNow])
    static let spaceAutofill = BrowserSettingsSection(
        name: "spaceAutofill", title: "Passwords and Autofill",
        searchTerms: "passwords autofill",
        rows: [.spacePasswordsAndAutofill])
    /// Shown for a Space in a group of more than one.
    static let spaceSeparatePinnedTabs = BrowserSettingsSection(
        name: "spaceSeparatePinnedTabs", title: "Pinned tabs",
        searchTerms: "separate pinned tabs group",
        rows: [.separatePinnedTabs],
        isShownForSpace: { browser, space in browser.groupMembers(of: space).count > 1 })
    static let spaceDownloads = BrowserSettingsSection(
        name: "spaceDownloads", title: "Downloads",
        searchTerms:
            "downloads folder save location ask where to save choose folder download location ask where to save each download",
        rows: downloadRows
    )
    static let spaceDeletion = BrowserSettingsSection(
        name: "spaceDeletion", title: "Delete Space",
        searchTerms: "delete Space remove",
        rows: [.groupSuccessor])

    // MARK: - Platform rows

    /// Only the Mac can ask where each download goes; iOS saves to the
    /// Space's folder.
    private static var downloadRows: [BrowserSettingsRow] {
        let shared: [BrowserSettingsRow] = [.downloadLocation, .chooseDownloadFolder, .resetDownloadFolder]
        #if os(macOS)
            return [.askWhereToSave] + shared
        #else
            return shared
        #endif
    }
}
