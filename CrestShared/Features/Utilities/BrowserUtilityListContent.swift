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

struct BrowserUtilityListContent: View {
    let surface: BrowserUtilitySurface
    let space: SpaceModel
    let downloads: [DownloadState]
    let searchText: String
    let filter: BrowserUtilityListFilter
    let actions: BrowserUtilityListActions
    var dismissOnBlankSpace: (() -> Void)? = nil
    /// The images the listed tabs wear, as the read model holds them.
    var favicons: FaviconAssets? = nil
    /// Whether the list draws rows or tiles.
    var layout: BrowserUtilityListLayout = .list
    var preparationClock: BrowserUtilityListClock = .live
    var preparationCalendar: Calendar = .autoupdatingCurrent

    @Environment(\.browserSpaceContentIsLocked) private var isLocked
    @State private var preparedRequest: BrowserUtilityListRequest?
    @State private var sections: [BrowserUtilityListSection] = []

    var body: some View {
        // Built once per update: a Space group's history is merged to build
        // it.
        let request = request
        let presentationRequest = presentationRequest(for: request)
        let isLoading = presentationRequest?.surface != request.surface
        BrowserUtilityListPresentation(
            surface: surface,
            searchText: searchText,
            filter: filter,
            presentationRequest: presentationRequest,
            sections: sections,
            downloads: isLocked ? [] : downloads,
            actions: actions,
            dismissOnBlankSpace: dismissOnBlankSpace,
            layout: layout,
            isLoading: isLoading
        )
        .environment(\.browserFavicons, favicons)
        .accessibilityIdentifier(BrowserUtilityAccessibilityID.list(surface))
        .preference(key: BrowserUtilityListLoadingKey.self, value: isLoading)
        .onAppear { prepareSmallListAtOnce(request) }
        .onChange(of: request.surface) { prepareSmallListAtOnce(request) }
        .task(id: request) {
            await refreshSections(for: request)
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

    /// The request whose rows stand for `request`'s: an earlier search of
    /// the same Space's list may stand in while its own rows are prepared.
    /// Another view's rows never show; the list waits under the cover.
    private func presentationRequest(for request: BrowserUtilityListRequest) -> BrowserUtilityListRequest? {
        guard let preparedRequest,
            preparedRequest.hasSamePresentationOwnership(as: request)
        else { return nil }
        return preparedRequest
    }

    /// Prepares a list small enough to sort in the same frame before it
    /// draws, so it arrives with its rows rather than empty. Longer lists
    /// prepare off the main thread, under the loading cover.
    private func prepareSmallListAtOnce(_ request: BrowserUtilityListRequest) {
        guard request.itemCount <= BrowserUtilityListPreparation.immediateItemLimit else { return }
        sections = BrowserUtilityListPreparation.sections(
            for: request, now: preparationClock.currentDate(), calendar: preparationCalendar)
        preparedRequest = request
    }

    @MainActor
    private func refreshSections(for request: BrowserUtilityListRequest) async {
        while !Task.isCancelled {
            let now = preparationClock.currentDate()
            guard let deadline = await prepareSections(for: request, now: now), !Task.isCancelled
            else { return }

            let delay = max(deadline.timeIntervalSinceNow, 0.1)
            do {
                try await Task.sleep(for: .seconds(delay))
            } catch {
                return
            }
        }
    }

    /// Prepares `request`'s rows off the main thread and shows them, and
    /// answers when they next change with the time alone, or nil where they
    /// never do.
    @MainActor
    private func prepareSections(
        for request: BrowserUtilityListRequest,
        now: Date
    ) async -> Date? {
        if let preparedRequest,
            preparedRequest.searchText != request.searchText
        {
            try? await Task.sleep(
                for: BrowserUtilityListPreparation.searchDebounce
            )
            guard !Task.isCancelled else { return nil }
        }
        let calendar = preparationCalendar
        let refreshesOverTime = preparationClock.refreshesOverTime
        let preparation = Task.detached(priority: .userInitiated) {
            let sections = BrowserUtilityListPreparation.sections(for: request, now: now, calendar: calendar)
            let deadline =
                refreshesOverTime
                ? BrowserUtilityListPreparation.nextRefreshDate(for: request, now: now, calendar: calendar) : nil
            return (sections: sections, deadline: deadline)
        }
        let prepared = await withTaskCancellationHandler {
            await preparation.value
        } onCancel: {
            preparation.cancel()
        }
        guard !Task.isCancelled else { return nil }

        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            sections = prepared.sections
            preparedRequest = request
        }
        return prepared.deadline
    }

}

#Preview("History Results", traits: .fixedLayout(width: 360, height: 420)) {
    if let space = BrowserUtilityListPreviewFixture.historySpaceModel {
        BrowserUtilityListContent(
            surface: .history,
            space: space,
            downloads: [],
            searchText: "",
            filter: .all,
            actions: BrowserUtilityListActions(),
            preparationClock: .fixed(
                BrowserUtilityListPreviewFixture.referenceDate
            ),
            preparationCalendar: BrowserUtilityListPreviewFixture.fixedCalendar
        )
    }
}
