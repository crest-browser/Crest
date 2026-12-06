import SwiftUI

enum BrowserUtilityListItem: Identifiable, Equatable, Sendable {
    case archive(ArchivedTabState)
    case history(HistoryEntryState)
    case download(DownloadState)

    var id: BrowserUtilityListItemID {
        switch self {
        case .archive(let item): .archive(item.tab.id)
        case .history(let item): .history(item.id)
        case .download(let item): .download(item.id)
        }
    }

    var isDownload: Bool {
        if case .download = self { true } else { false }
    }

    // MARK: - Initializers

    /// The item a row of the core's answer lists.
    init(_ row: UtilityListRow) {
        switch row {
        case .archiveUtilityRow(let row): self = .archive(row.archivedTab)
        case .historyUtilityRow(let row): self = .history(row.historyEntry)
        case .downloadUtilityRow(let row): self = .download(row.presentation.download)
        }
    }
}

enum BrowserUtilityListItemID: Hashable, Sendable {
    case archive(UUID)
    case history(UUID)
    case download(UUID)
}

/// A timeline section as the core heads it: its running head, the date set
/// beside it, and the items it holds, newest first.
struct BrowserUtilityListSection: Identifiable, Sendable {
    let id: String
    let title: String
    let caption: String
    let items: [BrowserUtilityListItem]
    /// Precomputed flag so download reconciliation skips pure-history sections
    /// in O(1) without scanning or copying thousands of history items.
    let hasDownloads: Bool

    init(id: String, title: String, caption: String, items: [BrowserUtilityListItem], hasDownloads: Bool? = nil) {
        self.id = id
        self.title = title
        self.caption = caption
        self.items = items
        self.hasDownloads = hasDownloads ?? items.contains(where: \.isDownload)
    }

    /// The section the core's answer gives.
    init(_ section: UtilityListSection) {
        var hasDownloads = false
        let items: [BrowserUtilityListItem] = section.rows.map { row in
            let item = BrowserUtilityListItem(row)
            if item.isDownload { hasDownloads = true }
            return item
        }
        self.init(
            id: section.id, title: section.title, caption: section.caption,
            items: items, hasDownloads: hasDownloads
        )
    }
}

/// Slices a multi-section utility list to at most `limit` items so switching
/// between long histories builds only the initial visible window on the first
/// frame and expands seamlessly as the user scrolls deeper.
enum BrowserUtilityListWindow {
    static let initialLimit = 200
    static let pageSize = 300

    static func slice(
        _ sections: [BrowserUtilityListSection],
        limit: Int
    ) -> (sections: [BrowserUtilityListSection], hasMore: Bool) {
        guard limit != Int.max else { return (sections, false) }
        var remaining = max(0, limit)
        var sliced: [BrowserUtilityListSection] = []
        sliced.reserveCapacity(min(sections.count, 16))
        for (index, section) in sections.enumerated() {
            guard remaining > 0 else {
                let hasRemainingItems = sections[index...].contains { !$0.items.isEmpty }
                return (sliced, hasRemainingItems)
            }
            if section.items.count <= remaining {
                sliced.append(section)
                remaining -= section.items.count
            } else {
                sliced.append(
                    BrowserUtilityListSection(
                        id: section.id,
                        title: section.title,
                        caption: section.caption,
                        items: Array(section.items.prefix(remaining)),
                        hasDownloads: section.hasDownloads
                    )
                )
                return (sliced, true)
            }
        }
        return (sliced, false)
    }
}

extension EnvironmentValues {
    /// The images the tabs a utility list shows wear, which the list's host
    /// reads from the core's read model.
    @Entry var browserFavicons: FaviconAssets? = nil
}
