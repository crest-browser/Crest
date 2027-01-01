import Foundation

/// Only edits available on the Search page can cross the page boundary.
private protocol BrowserSearchPageEdit: Intent {}
extension ChooseDefaultSearch: BrowserSearchPageEdit {}
extension ChoosePrivateSearch: BrowserSearchPageEdit {}
extension RemoveSearchProvider: BrowserSearchPageEdit {}
extension SaveSearchProvider: BrowserSearchPageEdit {}
extension SetSearchOption: BrowserSearchPageEdit {}
extension SetSearchProviderEnabled: BrowserSearchPageEdit {}
extension SetSearchShortcuts: BrowserSearchPageEdit {}
extension SetSearchSuggestions: BrowserSearchPageEdit {}

private protocol BrowserPalettePageEdit: AppPreferenceIntent {
    var workspaceID: UUID { get }
}
extension ChoosePaletteLayout: BrowserPalettePageEdit {}
extension ChooseProviderSpaceTrigger: BrowserPalettePageEdit {}
extension LimitPaletteSource: BrowserPalettePageEdit {}
extension MovePaletteSection: BrowserPalettePageEdit {}
extension RestorePaletteSectionOrder: BrowserPalettePageEdit {}
extension SetPaletteSourceOffered: BrowserPalettePageEdit {}

@MainActor
struct BrowserSearchPageSession: BrowserPageSession {
    // MARK: - Variables

    let browser: BrowserStore
    let confirm: (SettingsConfirmedCommit) -> Void
    let document = BrowserInternalPage.Document.search
    var core: CrestCore { browser.core }

    private var question: SettingsPageContent {
        SettingsPageContent(
            destination: .search, workspaceID: browser.family.workspaceID, systemFeatures: [],
            windowID: browser.windowID)
    }

    private var preferences: BrowserAppPreferenceStore { .shared }
    private var workspaceID: UUID { preferences.workspaceID ?? browser.family.workspaceID }

    // MARK: - Actions - Reading

    func follow(owner: AnyObject, refresh: @escaping @MainActor () -> Void) {
        if browser.core.state.searchCatalog == nil { BrowserSearchCatalog.restore(into: browser.core) }
        browser.core.follow(question, owner: owner, refresh: refresh)
    }

    func snapshot() throws -> Data {
        guard let catalog = core.state.searchCatalog else { throw WireError.truncated }
        var writer = WireWriter()
        writer.writeUUID(workspaceID)
        preferences.palette.encode(into: &writer)
        catalog.encode(into: &writer)
        var data = Data(writer.bytes)
        data.append(contentsOf: try core.encodedAnswer(question))
        return data
    }

    func preview(_ data: Data) throws -> Data {
        var reader = WireReader(Array(data))
        let preview = try SearchProviderPreview(from: &reader)
        try reader.finish()
        return Data(try browser.core.encodedAnswer(preview))
    }

    // MARK: - Actions - Editing

    func respond(to message: BrowserInternalPage.Message, data: Data) throws -> Data {
        if message == .preview { return try preview(data) }
        guard message == .edit else { throw WireError.malformed("Unavailable Search action") }
        let intent = try decode(data)
        if intent is ClearPaletteChoices {
            confirm(
                SettingsConfirmedCommit(
                    title: String(localized: SettingsLabel.clearLearnedChoicesQuestion.text),
                    message: String(localized: SettingsLabel.clearLearnedChoicesMessage.text),
                    confirmTitle: String(localized: SettingsLabel.clearLearnedChoices.text), isDestructive: true,
                    intent: intent))
            return Data()
        }
        if intent is ResetSearchProviders {
            confirm(
                SettingsConfirmedCommit(
                    title: String(localized: SettingsLabel.restoreProvidersQuestion.text),
                    message: String(localized: SettingsLabel.restoreProvidersMessage.text),
                    confirmTitle: String(localized: SettingsLabel.restoreDefaults.text), isDestructive: true,
                    intent: intent))
            return Data()
        }
        guard permits(intent) else { throw WireError.malformed("Unavailable Search edit") }
        return send(intent)
    }

    private func permits(_ intent: any Intent) -> Bool {
        if let edit = intent as? any BrowserPalettePageEdit { return edit.workspaceID == workspaceID }
        if let edit = intent as? SetAppPreferenceSwitch {
            return edit.workspaceID == workspaceID
                && [
                    .searchesSitesWithTab, .showsPaletteTopHit, .prefersOpenTabs, .showsPaletteReasons,
                    .prefersSitesOverSearch, .completesInline, .learnsPaletteChoices,
                ].contains(edit.choice)
        }
        return intent is any BrowserSearchPageEdit
    }
}
