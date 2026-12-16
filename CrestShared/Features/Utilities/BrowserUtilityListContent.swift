import Foundation
import SwiftUI

// MARK: - Types

/// Whether a Library list has waited long enough for another view's rows
/// that the shell covers it while they are answered.
struct BrowserUtilityListLoadingKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

extension EnvironmentValues {
    /// Whether the shell covers a Library list while its rows are answered,
    /// so the list shows no progress of its own beneath the cover.
    @Entry var browserUtilityListLoadingIsCovered = false
}

/// A Space's utility list, as the core answers for it. The core sorts,
/// filters, searches and heads the list in a background task, so a long
/// history never holds up the main thread; the main actor publishes the
/// rows in one step.
///
/// The rows of another of the Space's views stand in while the new view is
/// answered, only until the wait is long enough to notice; then the list
/// clears, and the shell covers it until its rows arrive. An earlier
/// search's rows stand in until the new search's arrive.
struct BrowserUtilityListContent: View {
    // MARK: - Static Variables

    /// How long typing rests before the list asks the core for a new search.
    private static let searchDebounce = Duration.milliseconds(60)

    /// How long an offscreen Space waits before asking the core for a surface
    /// change, so rapid clicks between Library tabs spend zero work on Spaces
    /// outside the viewport.
    private static let offscreenDeferral = Duration.milliseconds(250)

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
    @Environment(\.sidebarSpaceIsSelected) private var isSpaceSelected
    @State private var filters: [BrowserUtilitySurface: [LibraryChip]] = [:]
    @State private var loadedRequest: BrowserUtilityListRequest?
    @State private var answer: BrowserUtilityListAnswer?
    /// The list whose wait has run long enough to cover, or nil.
    @State private var coveredListing: BrowserUtilityListing?

    private var isVisibleSpace: Bool {
        isSpaceSelected ?? true
    }

    var body: some View {
        // Built once per update: a Space group's history is merged to build it.
        let currentRequest = request
        let cached =
            isVisibleSpace
            ? BrowserUtilityListCache.shared.answer(for: currentRequest, workspaceID: browser.family.workspaceID)
            : nil
        let displayedRequest = cached != nil ? currentRequest : shownRequest(for: currentRequest)
        let displayedAnswer = cached ?? answer
        let awaitedListing = awaitedListing(shown: displayedRequest, for: currentRequest)
        let isCovered = awaitedListing != nil && awaitedListing == coveredListing
        let current = displayedRequest == currentRequest && !isLocked && isVisibleSpace ? displayedAnswer : nil
        VStack(spacing: 0) {
            BrowserLibraryFilters(
                surface: surface,
                chips: Binding(get: { filters[surface, default: []] }, set: { filters[surface] = $0 }),
                websites: current?.websites ?? [],
                selection: current?.selection, remove: remove
            )
            .id(currentRequest.assignment)
            .id(surface)
            BrowserUtilityListPresentation(
                presentationRequest: isCovered ? nil : displayedRequest,
                answer: displayedAnswer,
                downloads: isLocked ? [] : downloads,
                actions: actions,
                dismissOnBlankSpace: dismissOnBlankSpace,
                layout: layout
            )
            .allowsHitTesting(current != nil)
            .environment(
                \.libraryRowActions,
                current == nil
                    ? nil
                    : BrowserLibraryRowActions(
                        assignment: currentRequest.assignment, surface: surface, remove: remove, filter: filterWebsite)
            )
        }
        .environment(\.browserFavicons, favicons)
        .accessibilityIdentifier(BrowserUtilityAccessibilityID.list(surface))
        .preference(key: BrowserUtilityListLoadingKey.self, value: isCovered)
        .task(id: LoadTrigger(request: currentRequest, isVisibleSpace: isVisibleSpace)) {
            await load(currentRequest, isVisibleSpace: isVisibleSpace)
        }
        .task(id: awaitedListing) {
            await cover(awaitedListing)
        }
    }

    private struct LoadTrigger: Equatable {
        let request: BrowserUtilityListRequest
        let isVisibleSpace: Bool
    }

    private var request: BrowserUtilityListRequest {
        BrowserUtilityListRequest(
            surface: surface,
            space: space,
            downloads: downloads,
            searchText: searchText,
            filter: filter,
            chips: filters[surface, default: []], isUnlocked: !isLocked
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

    /// The list `request` waits for when no rows of its own view are shown,
    /// or nil when they are, if only for an earlier search.
    private func awaitedListing(
        shown: BrowserUtilityListRequest?, for request: BrowserUtilityListRequest
    ) -> BrowserUtilityListing? {
        if let shown, shown.showsSameView(as: request) { return nil }
        return request.listing
    }

    // MARK: - Actions - Library

    private func filterWebsite(_ host: String, excluded: Bool) {
        var chips = filters[surface, default: []]
        chips.removeAll { $0.field.suggestsHosts && (!excluded || $0.value == host) }
        chips.append(LibraryChip(field: .website, choice: nil, value: host, excluded: excluded, start: nil, until: nil))
        filters[surface] = chips
    }

    private func remove(_ selection: LibrarySelection) {
        guard isVisibleSpace, browser.selectedSpaceID == space.id, !isLocked, selection.profileID == space.profileID
        else { return }
        _ = try? browser.core.send(
            ClearLibrary(
                workspaceID: browser.family.workspaceID, spaceID: space.id, surface: surface.core, selection: selection)
        )
    }

    // MARK: - Actions - Loading

    /// Asks the core for `request`'s list away from the main thread and shows
    /// it, then asks again each time the answer says time alone changes it.
    @MainActor
    private func load(_ request: BrowserUtilityListRequest, isVisibleSpace: Bool) async {
        if !isVisibleSpace {
            try? await Task.sleep(for: Self.offscreenDeferral)
            guard !Task.isCancelled else { return }
        }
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
            if isVisibleSpace {
                prewarmRemainingSurfaces(for: request, workspaceID: workspaceID, core: core)
            }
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
        let priority: TaskPriority = isVisibleSpace ? .userInitiated : .utility
        while !Task.isCancelled {
            let loading = Task.detached(priority: priority) {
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
            if isVisibleSpace {
                prewarmRemainingSurfaces(for: request, workspaceID: workspaceID, core: core)
            }

            guard let refreshesAt = loaded.refreshesAt else { return }
            do {
                try await Task.sleep(for: .seconds(max(refreshesAt.timeIntervalSinceNow, 0.1)))
            } catch {
                return
            }
        }
    }

    /// Covers the list once its wait for `listing` runs long enough to
    /// notice, so a view that is answered at once never flashes the cover.
    @MainActor
    private func cover(_ listing: BrowserUtilityListing?) async {
        if coveredListing != nil { coveredListing = nil }
        guard let listing else { return }
        try? await Task.sleep(for: CrestMotion.loadingCueDelay)
        guard !Task.isCancelled else { return }
        coveredListing = listing
    }

    /// Gently prewarms the remaining Library views for the visible Space in a
    /// single low-priority background task so clicking between `All`,
    /// `History`, `Archive`, and `Downloads` hits the cache synchronously.
    @MainActor
    private func prewarmRemainingSurfaces(
        for request: BrowserUtilityListRequest,
        workspaceID: UUID,
        core: CrestCore
    ) {
        guard request.isUnlocked, request.searchText.isEmpty, request.chips.isEmpty, request.filter == .everything
        else { return }
        let orderedSurfaces: [BrowserUtilitySurface] = [.history, .library, .archive, .downloads]
        var pending: [BrowserUtilityListRequest] = []
        for candidate in orderedSurfaces where candidate != request.surface {
            let candidateRequest = BrowserUtilityListRequest(
                surface: candidate,
                space: space,
                downloads: downloads,
                searchText: "",
                filter: .everything,
                isUnlocked: true
            )
            if BrowserUtilityListCache.shared.beginPrewarm(for: candidateRequest, workspaceID: workspaceID) {
                pending.append(candidateRequest)
            }
        }
        guard !pending.isEmpty else { return }
        Task.detached(priority: .utility) {
            for pendingRequest in pending {
                let loaded = BrowserUtilityListAnswer.load(pendingRequest, workspaceID: workspaceID, from: core)
                await MainActor.run {
                    BrowserUtilityListCache.shared.finishPrewarm(
                        loaded, for: pendingRequest, workspaceID: workspaceID)
                }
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
    private static let capacity = 24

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
