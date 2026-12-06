import Foundation
import SwiftUI

// MARK: - Types

/// Whether a Library list waits for the rows of the view it shows, for the
/// shell to cover it while they are prepared.
struct BrowserUtilityListLoadingKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

extension EnvironmentValues {
    /// Whether the shell covers a Library list while its rows are prepared,
    /// so the list shows no progress of its own beneath the cover.
    @Entry var browserUtilityListLoadingIsCovered = false
}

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
        BrowserUtilityListPresentation(
            presentationRequest: shownRequest,
            answer: answer,
            downloads: isLocked ? [] : downloads,
            actions: actions,
            dismissOnBlankSpace: dismissOnBlankSpace,
            layout: layout
        )
        .environment(\.browserFavicons, favicons)
        .accessibilityIdentifier(BrowserUtilityAccessibilityID.list(surface))
        .preference(key: BrowserUtilityListLoadingKey.self, value: shownRequest == nil)
        .task(id: request) {
            await load(request)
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
    private var shownRequest: BrowserUtilityListRequest? {
        guard let loadedRequest,
            loadedRequest.hasSamePresentationOwnership(as: request)
        else { return nil }
        return loadedRequest
    }

    // MARK: - Actions - Loading

    /// Asks the core for `request`'s list away from the main thread and shows
    /// it, then asks again each time the answer says time alone changes it.
    @MainActor
    private func load(_ request: BrowserUtilityListRequest) async {
        if let loadedRequest, loadedRequest.searchText != request.searchText {
            try? await Task.sleep(for: Self.searchDebounce)
            guard !Task.isCancelled else { return }
        }
        let core = browser.core
        let workspaceID = browser.family.workspaceID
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

            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                answer = loaded
                loadedRequest = request
            }

            guard let refreshesAt = loaded.refreshesAt else { return }
            do {
                try await Task.sleep(for: .seconds(max(refreshesAt.timeIntervalSinceNow, 0.1)))
            } catch {
                return
            }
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
