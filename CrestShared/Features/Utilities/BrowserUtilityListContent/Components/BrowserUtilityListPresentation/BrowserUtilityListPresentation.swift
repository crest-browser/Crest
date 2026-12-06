import SwiftUI

/// A utility list in its state: loading until the core's answer for the
/// Space arrives, then its rows or tiles, or why it is empty. Each list of
/// the Space is drawn afresh rather than from another's rows, so a long one
/// measures only the rows on screen, never every row it gains.
struct BrowserUtilityListPresentation: View {
    /// The request `answer` was given for, or nil while the list loads.
    let presentationRequest: BrowserUtilityListRequest?
    let answer: BrowserUtilityListAnswer?
    let downloads: [DownloadState]
    let actions: BrowserUtilityListActions
    let dismissOnBlankSpace: (() -> Void)?
    var layout: LibraryLayout = .list

    var body: some View {
        if let presentationRequest, let answer {
            if !visibleSections.isEmpty {
                if layout == .grid {
                    BrowserUtilityListSectionGrid(
                        sections: visibleSections,
                        assignment: presentationRequest.assignment,
                        actions: actions,
                        dismissOnBlankSpace: dismissOnBlankSpace
                    )
                    .id(presentationRequest.listing)
                } else {
                    BrowserUtilityListSectionList(
                        sections: visibleSections,
                        assignment: presentationRequest.assignment,
                        actions: actions,
                        dismissOnBlankSpace: dismissOnBlankSpace
                    )
                    .id(presentationRequest.listing)
                }
            } else if let empty = answer.empty {
                BrowserUtilityListEmptyState(empty: empty, dismiss: dismissOnBlankSpace)
            } else {
                // Its last downloads went since the core answered; the next
                // answer says why the list is empty.
                BrowserUtilityListBlankState(dismiss: dismissOnBlankSpace)
            }
        } else {
            BrowserUtilityListBlankState(dismiss: dismissOnBlankSpace)
        }
    }

    private var visibleSections: [BrowserUtilityListSection] {
        guard let presentationRequest, let answer else { return [] }
        return BrowserUtilityListReconciliation.sections(
            answer.sections,
            // The rows may still be another of the Space's lists for a
            // moment, answered for that list's surface.
            surface: presentationRequest.surface,
            profileID: presentationRequest.assignment.profileID,
            downloads: downloads
        )
    }
}
