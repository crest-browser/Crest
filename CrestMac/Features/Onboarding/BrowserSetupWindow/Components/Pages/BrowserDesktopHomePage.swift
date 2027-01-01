import SwiftUI

struct BrowserDesktopHomePage: View {
    let core: CrestCore
    @State private var failed = false

    var body: some View {
        if !failed, let assets = BrowserInternalPage.assets {
            BrowserInternalPage(assets: assets, page: HomeSession(core: core), failed: $failed)
        } else {
            BrowserSetupHomePage(core: core)
        }
    }
}

@MainActor
private final class HomeSession: BrowserPageSession {
    // MARK: - Variables

    let core: CrestCore
    let document = BrowserInternalPage.Document.home
    private let system = BrowserDefaultBrowserController()

    // MARK: - Initializers

    init(core: CrestCore) { self.core = core }

    // MARK: - Actions - Reading

    func follow(owner: AnyObject, refresh: @escaping @MainActor () -> Void) {
        if core.state.searchCatalog == nil { BrowserSearchCatalog.restore(into: core) }
        system.refreshStatus()
        observeChoices(refresh)
    }

    private func observeChoices(_ refresh: @escaping @MainActor () -> Void) {
        withObservationTracking {
            _ = (core.state.searchCatalog, core.state.filterLists, system.reading, system.message, system.isWorking)
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.observeChoices(refresh)
                refresh()
            }
        }
    }

    func snapshot() throws -> Data {
        guard let catalog = core.state.searchCatalog else { throw WireError.truncated }
        var writer = WireWriter()
        DefaultBrowserDisplay(reading: system.reading, request: system.request).encode(into: &writer)
        writer.writeString(system.message ?? "")
        writer.writeBool(system.isWorking)
        catalog.default.encode(into: &writer)
        writer.writeCount(catalog.defaultChoices.count)
        for choice in catalog.defaultChoices { choice.encode(into: &writer) }
        let lists = core.state.filterLists
        lists.level.encode(into: &writer)
        writer.writeBool(lists.isCustomized)
        return Data(writer.bytes)
    }

    // MARK: - Actions - Editing

    func respond(to message: BrowserInternalPage.Message, data: Data) throws -> Data {
        switch message {
        case .edit:
            let intent = try decode(data)
            guard intent is ChooseDefaultSearch || intent is SetContentBlockingLevel else {
                throw WireError.malformed("Unavailable setup edit")
            }
            return send(intent)
        case .check where data.isEmpty && !system.isWorking:
            system.refreshStatus()
        case .request where data.isEmpty && !system.isWorking:
            system.request?.visit(with: system)
        default:
            throw WireError.malformed("Unavailable setup action")
        }
        return Data()
    }
}
