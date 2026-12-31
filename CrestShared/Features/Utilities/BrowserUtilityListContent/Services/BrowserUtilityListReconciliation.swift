import Foundation

enum BrowserUtilityListReconciliation {
    /// `sections` as the core answered them, each download row showing its
    /// download as it is now, so progress moves without asking the core
    /// again, and without the downloads removed since.
    nonisolated static func sections(
        _ sections: [BrowserUtilityListSection],
        surface: BrowserUtilitySurface,
        downloadRows: [DownloadRowPresentation]
    ) -> [BrowserUtilityListSection] {
        guard surface.reads(.downloads), sections.contains(where: { !$0.downloadIndices.isEmpty }) else {
            return sections
        }

        let liveRows = Dictionary(
            downloadRows.lazy.map { ($0.download.id, $0) }, uniquingKeysWith: { first, _ in first })
        return sections.compactMap { section in
            guard !section.downloadIndices.isEmpty else { return section }
            var items = section.items
            var removed = false
            for index in section.downloadIndices {
                guard case .download(let answered) = items[index] else { continue }
                guard let current = liveRows[answered.download.id] else {
                    removed = true
                    continue
                }
                if current != answered { items[index] = .download(current) }
            }
            if removed {
                items.removeAll { item in
                    guard case .download(let row) = item else { return false }
                    return liveRows[row.download.id] == nil
                }
            }
            guard !items.isEmpty else { return nil }
            return BrowserUtilityListSection(
                id: section.id, title: section.title, caption: section.caption,
                items: items, downloadIndices: removed ? nil : section.downloadIndices)
        }
    }
}
