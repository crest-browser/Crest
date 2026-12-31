import Foundation

typealias BrowserUtilitySurface = UtilitySurface

extension UtilitySurface: Identifiable {
    // MARK: - Static Variables

    /// The Library's views in the order its picker offers them.
    static let libraryViews = all.sorted { $0.libraryViewRank < $1.libraryViewRank }

    // MARK: - Variables

    var id: String { name }
    var systemImage: String { symbol }

    // MARK: - Actions - Presentation

    /// Whether this surface lists `list`'s items, on their own or together.
    func reads(_ list: UtilitySurface) -> Bool {
        self == list || sources.contains(list)
    }

    /// The prompt of a search that names the Space it searches, beside that
    /// Space's crest, in the core's words.
    func searchPrompt(in spaceName: String) -> String {
        String(format: String(localized: spaceSearchPromptFormat), locale: .current, spaceName)
    }
}
