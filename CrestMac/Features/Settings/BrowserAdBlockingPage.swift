import Foundation

/// The core owns every list, rule and site. The Mac tracks the pending refresh and the search shown in this document.
@MainActor
final class BrowserAdBlockingPage {
    // MARK: - Variables

    private let core: CrestCore
    private let updater: BrowserFilterListUpdater?
    private var sites = BlockingSiteSettings(search: "")
    private var updating = false
    var refresh: (@MainActor () -> Void)?

    // MARK: - Initializers

    init(core: CrestCore, updater: BrowserFilterListUpdater?) {
        self.core = core
        self.updater = updater
    }

    // MARK: - Actions - Reading

    func encode(into writer: inout WireWriter) throws {
        try FiltersPageSnapshot(
            lists: core.state.filterLists, sites: core.query(sites), updating: updating
        ).encode(into: &writer)
    }

    func search(_ data: Data) throws -> Data {
        let query = try WireReader.payload(data, BlockingSiteSettings.init(from:))
        sites = query
        return Data(try core.encodedAnswer(query))
    }

    func check(_ data: Data) throws -> Data {
        let query = try WireReader.payload(data, CheckCustomFilterList.init(from:))
        return Data(try core.encodedAnswer(query))
    }

    // MARK: - Actions - Updates

    func update() {
        guard let updater, !updating else { return }
        updating = true
        refresh?()
        Task { [weak self] in
            await updater.check()
            self?.updating = false
            self?.refresh?()
        }
    }
}
