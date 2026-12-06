import Foundation
import SwiftUI

/// A Space's utility list, as the core answers for it. The core sorts,
/// filters, searches and heads the list in a background task, so a long
/// history never holds up the main thread; until the first answer for the
/// Space arrives the list shows its loading state, and then its rows, which
/// the main actor publishes in one step.
struct BrowserUtilityListContent: View {
    // MARK: - Static Variables

    /// How long typing rests before the list asks the core for a new search.
    private static let searchDebounce = Duration.milliseconds(60)

    // MARK: - Variables

    let surface: BrowserUtilitySurface
    let space: SpaceModel
    /// The browser whose core answers for the list.
    let browser: BrowserStore
    let downloads: [DownloadState]
    let searchText: String
    let filter: UtilityFilter
    let actions: BrowserUtilityListActions
    var dismissOnBlankSpace: (() -> Void)? = nil
    /// The images the listed tabs wear, as the read model holds them.
    var favicons: FaviconAssets? = nil
    /// Whether the list draws rows or tiles.
    var layout: LibraryLayout = .list

    @Environment(\.browserSpaceContentIsLocked) private var isLocked
    @State private var loadedRequest: BrowserUtilityListRequest?
    @State private var answer: BrowserUtilityListAnswer?

    var body: some View {
        let currentRequest = request
        let cached = BrowserUtilityListCache.shared.answer(
            for: currentRequest, workspaceID: browser.family.workspaceID)
        let displayedRequest = cached != nil ? currentRequest : shownRequest(for: currentRequest)
        let displayedAnswer = cached ?? answer
        BrowserUtilityListPresentation(
            presentationRequest: displayedRequest,
            answer: displayedAnswer,
            downloads: isLocked ? [] : downloads,
            actions: actions,
            dismissOnBlankSpace: dismissOnBlankSpace,
            layout: layout
        )
        .environment(\.browserFavicons, favicons)
        .accessibilityIdentifier(BrowserUtilityAccessibilityID.list(surface))
        .task(id: currentRequest) {
            await load(currentRequest)
        }
    }

    private var request: BrowserUtilityListRequest {
        BrowserUtilityListRequest(
            surface: surface,
            space: space,
            downloads: downloads,
            searchText: searchText,
            filter: filter,
            isUnlocked: !isLocked
        )
    }

    /// The request whose answer is shown: one for this Space, or nil while
    /// the list loads.
    private func shownRequest(for current: BrowserUtilityListRequest) -> BrowserUtilityListRequest? {
        guard let loadedRequest,
            loadedRequest.hasSamePresentationOwnership(as: current)
        else { return nil }
        return loadedRequest
    }

    // MARK: - Actions - Loading

    /// Asks the core for `request`'s list away from the main thread and shows
    /// it, then asks again each time the answer says time alone changes it.
    @MainActor
    private func load(_ request: BrowserUtilityListRequest) async {
        let workspaceID = browser.family.workspaceID
        let core = browser.core
        if let cached = BrowserUtilityListCache.shared.answer(for: request, workspaceID: workspaceID) {
            if loadedRequest != request || answer == nil {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    answer = cached
                    loadedRequest = request
                }
            }
            prewarmSiblingSurface(for: request, workspaceID: workspaceID, core: core)
            guard let refreshesAt = cached.refreshesAt else { return }
            do {
                try await Task.sleep(for: .seconds(max(refreshesAt.timeIntervalSinceNow, 0.1)))
            } catch {
                return
            }
        }
        if let loadedRequest, loadedRequest.searchText != request.searchText {
            try? await Task.sleep(for: Self.searchDebounce)
            guard !Task.isCancelled else { return }
        }
        while !Task.isCancelled {
            let loading = Task.detached(priority: .userInitiated) {
                BrowserUtilityListAnswer.load(request, workspaceID: workspaceID, from: core)
            }
            let loaded = await withTaskCancellationHandler {
                await loading.value
            } onCancel: {
                loading.cancel()
            }
            guard !Task.isCancelled else { return }

            BrowserUtilityListCache.shared.store(loaded, for: request, workspaceID: workspaceID)
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                answer = loaded
                loadedRequest = request
            }
            prewarmSiblingSurface(for: request, workspaceID: workspaceID, core: core)

            guard let refreshesAt = loaded.refreshesAt else { return }
            do {
                try await Task.sleep(for: .seconds(max(refreshesAt.timeIntervalSinceNow, 0.1)))
            } catch {
                return
            }
        }
    }

    /// Gently prewarms the most common sibling tab (`History` when on `All`,
    /// or `All` when on `History`) at utility priority so even the very first
    /// surface switch hits the cache synchronously.
    @MainActor
    private func prewarmSiblingSurface(
        for request: BrowserUtilityListRequest,
        workspaceID: UUID,
        core: CrestCore
    ) {
        guard request.isUnlocked, request.searchText.isEmpty, request.filter == .everything else { return }
        let siblingSurface: BrowserUtilitySurface
        switch request.surface {
        case .library: siblingSurface = .history
        case .history: siblingSurface = .library
        default: return
        }
        let siblingRequest = BrowserUtilityListRequest(
            surface: siblingSurface,
            space: space,
            downloads: downloads,
            searchText: "",
            filter: .everything,
            isUnlocked: true
        )
        guard BrowserUtilityListCache.shared.beginPrewarm(for: siblingRequest, workspaceID: workspaceID) else {
            return
        }
        Task.detached(priority: .utility) {
            let loaded = BrowserUtilityListAnswer.load(siblingRequest, workspaceID: workspaceID, from: core)
            await MainActor.run {
                BrowserUtilityListCache.shared.finishPrewarm(
                    loaded, for: siblingRequest, workspaceID: workspaceID)
            }
        }
    }
}

/// Small LRU cache of recent `UtilityList` answers keyed by `(workspaceID, request)`.
/// Because `BrowserUtilityListRequest` carries O(1) archive/history revisions and
/// download membership identities, any real data change misses automatically while
/// rapid surface swaps (`All` <-> `History` <-> `Archive` <-> `Downloads`) and
/// closing/reopening the Library resolve synchronously with zero FFI round-trip.
@MainActor
private final class BrowserUtilityListCache {
    private struct Entry {
        let workspaceID: UUID
        let request: BrowserUtilityListRequest
        let answer: BrowserUtilityListAnswer
    }

    static let shared = BrowserUtilityListCache()
    private static let capacity = 12

    private var entries: [Entry] = []
    private var inFlightPrewarms: [(workspaceID: UUID, request: BrowserUtilityListRequest)] = []

    func answer(for request: BrowserUtilityListRequest, workspaceID: UUID) -> BrowserUtilityListAnswer? {
        guard let index = entries.firstIndex(where: { $0.workspaceID == workspaceID && $0.request == request }) else {
            return nil
        }
        let entry = entries[index]
        if let refreshesAt = entry.answer.refreshesAt, refreshesAt <= Date() {
            entries.remove(at: index)
            return nil
        }
        if index != entries.count - 1 {
            entries.remove(at: index)
            entries.append(entry)
        }
        return entry.answer
    }

    func beginPrewarm(for request: BrowserUtilityListRequest, workspaceID: UUID) -> Bool {
        if answer(for: request, workspaceID: workspaceID) != nil { return false }
        if inFlightPrewarms.contains(where: { $0.workspaceID == workspaceID && $0.request == request }) {
            return false
        }
        inFlightPrewarms.append((workspaceID, request))
        return true
    }

    func finishPrewarm(
        _ answer: BrowserUtilityListAnswer, for request: BrowserUtilityListRequest, workspaceID: UUID
    ) {
        inFlightPrewarms.removeAll { $0.workspaceID == workspaceID && $0.request == request }
        store(answer, for: request, workspaceID: workspaceID)
    }

    func store(_ answer: BrowserUtilityListAnswer, for request: BrowserUtilityListRequest, workspaceID: UUID) {
        if let index = entries.firstIndex(where: { $0.workspaceID == workspaceID && $0.request == request }) {
            entries.remove(at: index)
        }
        entries.append(Entry(workspaceID: workspaceID, request: request, answer: answer))
        if entries.count > Self.capacity {
            entries.removeFirst(entries.count - Self.capacity)
        }
    }
}

#Preview("History Results", traits: .fixedLayout(width: 360, height: 420)) {
    let browser = BrowserUtilityListPreviewFixture.historyBrowser
    if let space = browser.spaceModel(BrowserUtilityListPreviewFixture.historySpace.id) {
        BrowserUtilityListContent(
            surface: .history,
            space: space,
            browser: browser,
            downloads: [],
            searchText: "",
            filter: .everything,
            actions: BrowserUtilityListActions()
        )
    }
}
