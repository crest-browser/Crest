import Foundation

@MainActor
final class BrowserSettingsPageSession: BrowserPageSession {
    // MARK: - Variables

    private let browser: BrowserStore
    private let question: SettingsPageContent
    private let confirm: (SettingsConfirmedCommit) -> Void
    private let icon: () -> Void
    private let more: () -> Void
    private let peek: (() -> Void)?

    var core: CrestCore { browser.core }
    var document: BrowserInternalPage.Document { .settings(question.destination) }

    // MARK: - Initializers

    init(
        browser: BrowserStore, destination: SettingsDestination, icon: @escaping () -> Void, more: @escaping () -> Void,
        peek: (() -> Void)?, confirm: @escaping (SettingsConfirmedCommit) -> Void
    ) {
        self.browser = browser
        question = SettingsPageContent(
            destination: destination, workspaceID: browser.family.workspaceID, systemFeatures: [],
            windowID: browser.windowID)
        self.icon = icon
        self.more = more
        self.peek = peek
        self.confirm = confirm
    }

    // MARK: - Actions - Reading

    func follow(owner: AnyObject, refresh: @escaping @MainActor () -> Void) {
        if question.destination == .search, core.state.searchCatalog == nil { BrowserSearchCatalog.restore(into: core) }
        if question.destination == .tabs { observeTidy(refresh) }
        core.follow(question, owner: owner, refresh: refresh)
    }

    private func observeTidy(_ refresh: @escaping @MainActor () -> Void) {
        withObservationTracking {
            _ = (TabTidying.shared.isOn, TabTidying.shared.settingsFootnote)
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.observeTidy(refresh)
                refresh()
            }
        }
    }

    func snapshot() throws -> Data {
        var writer = WireWriter()
        question.destination.encode(into: &writer)
        switch question.destination {
        case .lookAndFeel:
            let appearance = BrowserDeviceAppearanceStore.shared
            let custom = appearance.tabs.color ?? appearance.address.color
            (browser.shownSpace?.identity.look.paint.primary ?? SpaceBranding.fallbackColor).encode(into: &writer)
            writer.writePresence(custom != nil)
            custom?.encode(into: &writer)
        case .tabs:
            let tidy = TabTidying.shared
            writer.writeBool(tidy.isOn)
            writer.writeBool(tidy.canToggle)
            writer.writeString(String(localized: tidy.settingsFootnote))
        case .search:
            guard let catalog = core.state.searchCatalog else { throw WireError.truncated }
            let preferences = BrowserAppPreferenceStore.shared
            writer.writeUUID(preferences.workspaceID ?? question.workspaceID)
            preferences.palette.encode(into: &writer)
            catalog.encode(into: &writer)
        default: break
        }
        var data = Data(writer.bytes)
        data.append(contentsOf: try core.encodedAnswer(question))
        return data
    }

    // MARK: - Actions - Editing

    func respond(to message: BrowserInternalPage.Message, data: Data) throws -> Data {
        switch message {
        case .preview where question.destination == .search:
            var reader = WireReader(Array(data))
            let preview = try SearchProviderPreview(from: &reader)
            try reader.finish()
            return Data(try core.encodedAnswer(preview))
        case .icon where question.destination == .lookAndFeel && data.isEmpty:
            icon()
        case .more where question.destination == .lookAndFeel && data.isEmpty:
            more()
        case .tidy where question.destination == .tabs && data.isEmpty && TabTidying.shared.canToggle:
            TabTidying.shared.isOn.toggle()
        case .edit:
            let edit = SettingsPageEdit(
                destination: question.destination, workspaceID: question.workspaceID,
                windowID: browser.windowID, edit: try decode(data))
            switch try core.query(edit).change {
            case .settingsImmediateCommit(let change):
                if change.intent is ShowSamplePeek { peek?() } else { return send(change.intent) }
            case .settingsConfirmedCommit(let change): confirm(change)
            default: throw WireError.malformed("Unavailable settings edit")
            }
        default: throw WireError.malformed("Unavailable settings action")
        }
        return Data()
    }
}
