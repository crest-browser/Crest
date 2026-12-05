import SwiftUI

struct BrowserUtilityListPresentation: View {
    let surface: BrowserUtilitySurface
    let searchText: String
    let filter: BrowserUtilityListFilter
    let presentationRequest: BrowserUtilityListRequest?
    let sections: [BrowserUtilityListSection]
    let downloads: [DownloadState]
    let actions: BrowserUtilityListActions
    let dismissOnBlankSpace: (() -> Void)?
    var layout: BrowserUtilityListLayout = .list
    /// Whether the rows of the view shown are still being prepared. Another
    /// view's rows never stand in for them: the shell covers the list until
    /// they arrive.
    var isLoading = false

    var body: some View {
        if let presentationRequest, !isLoading {
            if visibleSections.isEmpty {
                BrowserUtilityListEmptyState(
                    surface: surface,
                    searchText: searchText,
                    filter: filter,
                    dismiss: dismissOnBlankSpace
                )
            } else if layout == .grid {
                BrowserUtilityListSectionGrid(
                    sections: visibleSections,
                    assignment: presentationRequest.assignment,
                    actions: actions,
                    dismissOnBlankSpace: dismissOnBlankSpace
                )
                // Each view draws a list of its own rather than reshaping
                // another's row by row, which costs the main thread a turn
                // for every row of a long history.
                .id(presentationRequest.surface)
            } else {
                BrowserUtilityListSectionList(
                    sections: visibleSections,
                    assignment: presentationRequest.assignment,
                    actions: actions,
                    dismissOnBlankSpace: dismissOnBlankSpace
                )
                .id(presentationRequest.surface)
            }
        } else {
            BrowserUtilityListBlankState(dismiss: dismissOnBlankSpace)
        }
    }

    private var visibleSections: [BrowserUtilityListSection] {
        guard let presentationRequest else { return [] }
        return BrowserUtilityListReconciliation.sections(
            preparedSections: sections,
            // The rows may still be another of the Space's lists for a
            // moment, prepared for that list's surface.
            surface: presentationRequest.surface,
            assignment: presentationRequest.assignment,
            downloads: downloads,
            searchText: searchText,
            filter: filter
        )
    }
}
