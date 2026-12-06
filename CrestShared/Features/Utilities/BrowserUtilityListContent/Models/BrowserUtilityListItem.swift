import SwiftUI

enum BrowserUtilityListItem: Identifiable, Sendable {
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

    init(id: String, title: String, caption: String, items: [BrowserUtilityListItem]) {
        self.id = id
        self.title = title
        self.caption = caption
        self.items = items
    }

    /// The section the core's answer gives.
    init(_ section: UtilityListSection) {
        self.init(
            id: section.id, title: section.title, caption: section.caption,
            items: section.rows.map(BrowserUtilityListItem.init))
    }
}

extension EnvironmentValues {
    /// The images the tabs a utility list shows wear, which the list's host
    /// reads from the core's read model.
    @Entry var browserFavicons: FaviconAssets? = nil
}
