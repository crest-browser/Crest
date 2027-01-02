import Foundation

struct BrowserWebKitFeatureFlagGroup: Identifiable, Equatable {
    let category: BrowserWebKitFeatureCategory
    let flags: [BrowserWebKitFeatureFlag]

    var id: Int { category.id }
}

struct BrowserWebKitFeatureFlagFilter: Equatable {
    // MARK: - Variables

    var searchText = ""
    var status: BrowserWebKitFeatureStatus?
    var category: BrowserWebKitFeatureCategory?
    var showsOnlyChanged = false

    // MARK: - Actions - Filtering

    func groups(
        from groups: [BrowserWebKitFeatureFlagGroup],
        isChanged: (String) -> Bool
    ) -> [BrowserWebKitFeatureFlagGroup] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty, status == nil, !showsOnlyChanged {
            guard let category else { return groups }
            return groups.filter { $0.category == category }
        }
        return groups.compactMap { group in
            guard category == nil || category == group.category else { return nil }
            let flags = group.flags.filter { matches($0, query: query, isChanged: isChanged) }
            return flags.isEmpty ? nil : BrowserWebKitFeatureFlagGroup(category: group.category, flags: flags)
        }
    }

    private func matches(
        _ flag: BrowserWebKitFeatureFlag,
        query: String,
        isChanged: (String) -> Bool
    ) -> Bool {
        guard status == nil || flag.status == status else { return false }
        guard !showsOnlyChanged || isChanged(flag.key) else { return false }
        return query.isEmpty
            || flag.searchText.localizedCaseInsensitiveContains(query)
    }
}
