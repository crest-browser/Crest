import Foundation

enum BrowserUtilityListReconciliation {
    /// Drops only records removed since the last answer. A progress
    /// update never changes the sections.
    nonisolated static func sections(
        _ sections: [BrowserUtilityListSection], keeping exists: (UUID) -> Bool
    ) -> [BrowserUtilityListSection] {
        sections.compactMap { section in
            guard !section.downloadIndices.isEmpty else { return section }
            var removed: Set<UUID> = []
            for index in section.downloadIndices {
                if case .download(let row) = section.items[index], !exists(row.id) {
                    removed.insert(row.id)
                }
            }
            guard !removed.isEmpty else { return section }
            let items = section.items.filter { item in
                guard case .download(let row) = item else { return true }
                return !removed.contains(row.id)
            }
            guard !items.isEmpty else { return nil }
            return BrowserUtilityListSection(
                id: section.id, title: section.title, caption: section.caption, items: items)
        }
    }
}
