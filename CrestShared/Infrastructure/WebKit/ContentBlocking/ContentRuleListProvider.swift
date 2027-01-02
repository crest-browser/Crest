import Foundation
import WebKit

/// WebKit compiles only missing lists. The core decides when an older
/// set can safely leave the shared store.
@MainActor
final class BrowserContentRuleListProvider: BrowserContentRuleListProviding {
    // MARK: - Static Variables

    /// How an isolated launch names its store in the temporary folder, its
    /// process identifier following.
    nonisolated private static let isolatedStorePrefix = "CrestIsolatedContentRules-"
    /// This process's isolated store, which goes when the process exits.
    nonisolated(unsafe) private static var isolatedStore: URL?

    // MARK: - Variables

    private let core: CrestCore
    private let ruleListStore: WKContentRuleListStore?
    private var cached: (set: ContentRuleListSet, lists: [WKContentRuleList])?

    // MARK: - Initializers

    init(core: CrestCore, ruleListStore: WKContentRuleListStore? = .default()) {
        self.core = core
        self.ruleListStore = ruleListStore
    }

    /// The provider a launch uses: an isolated launch compiles into a store of
    /// its own under the temporary folder, which no other launch reads and
    /// which goes when the launch ends.
    static func forLaunch(
        core: CrestCore,
        launchEnvironment: BrowserLaunchEnvironment = .current
    ) -> BrowserContentRuleListProvider {
        guard launchEnvironment.requiresIsolation else { return BrowserContentRuleListProvider(core: core) }
        let folder = isolatedStore ?? makeIsolatedStore()
        return BrowserContentRuleListProvider(core: core, ruleListStore: WKContentRuleListStore(url: folder))
    }

    // MARK: - Actions - Compiling

    func balancedRuleLists() async throws -> [WKContentRuleList] {
        guard let ruleListStore else { return [] }
        let set: ContentRuleListSet
        if let published = core.state.contentRuleLists {
            set = published
        } else {
            let answered = try await Self.firstLists(core)
            if core.state.contentRuleLists == nil { core.state.contentRuleLists = answered }
            set = core.state.contentRuleLists ?? answered
        }
        if let cached, cached.set == set { return cached.lists }

        var lists: [WKContentRuleList] = []
        for id in set.identifiers {
            if let existing = try? await BrowserContentRuleListCompiler.lookUp(identifier: id, store: ruleListStore) {
                lists.append(existing)
            } else {
                let source = try await Self.source(id, in: core)
                let compiled = try await BrowserContentRuleListCompiler.compile(
                    identifier: id, source: source, store: ruleListStore)
                lists.append(compiled)
            }
        }
        guard core.state.contentRuleLists == set else { return lists }
        cached = (set, lists)
        Task(priority: .utility) { [weak self] in
            let installed = await BrowserContentRuleListCompiler.availableIdentifiers(store: ruleListStore)
            guard let self, core.state.contentRuleLists == set,
                let unused = try? core.query(UnusedContentRuleLists(installed: installed))
            else { return }
            for id in unused where core.state.contentRuleLists == set {
                await BrowserContentRuleListCompiler.remove(identifier: id, store: ruleListStore)
            }
        }
        return lists
    }

    @concurrent private static func source(_ id: String, in core: CrestCore) async throws -> String {
        try core.query(ContentRuleListSource(identifier: id)).source
    }

    @concurrent private static func firstLists(_ core: CrestCore) async throws -> ContentRuleListSet {
        try core.query(ContentRuleLists())
    }

    // MARK: - Actions - Isolated Stores

    /// Makes this launch's store and removes it as the process exits. The
    /// stores of isolated launches that ended without removing theirs, such as
    /// one that was killed, go too.
    private static func makeIsolatedStore() -> URL {
        let temporary = FileManager.default.temporaryDirectory
        let folder = temporary.appendingPathComponent("\(isolatedStorePrefix)\(getpid())", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        isolatedStore = folder
        atexit {
            guard let store = BrowserContentRuleListProvider.isolatedStore else { return }
            try? FileManager.default.removeItem(at: store)
        }
        Task.detached(priority: .utility) { removeEndedIsolatedStores(in: temporary) }
        return folder
    }

    /// Removes each isolated store whose process no longer runs. A store whose
    /// process runs, or may run under a reused identifier, stays.
    nonisolated private static func removeEndedIsolatedStores(in temporary: URL) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: temporary.path)) ?? []
        for name in names where name.hasPrefix(isolatedStorePrefix) {
            guard let process = pid_t(name.dropFirst(isolatedStorePrefix.count)), process != getpid() else { continue }
            // Signal 0 asks whether the process exists without reaching it.
            guard kill(process, 0) == -1, errno == ESRCH else { continue }
            try? FileManager.default.removeItem(at: temporary.appendingPathComponent(name, isDirectory: true))
        }
    }
}
