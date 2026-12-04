import Foundation

/// How the Library lays out what it lists: in rows, as the sidebar lists its
/// tabs, or in tiles two to a row that show each file and page larger. The
/// chosen layout is remembered by its name, so a name never changes.
struct BrowserUtilityListLayout: Hashable, Identifiable, RawRepresentable, Sendable {
    // MARK: - Static Variables

    static let list = BrowserUtilityListLayout(
        name: "list", title: "List", showTitle: "Show as List", systemImage: "list.bullet")
    static let grid = BrowserUtilityListLayout(
        name: "grid", title: "Grid", showTitle: "Show as Grid", systemImage: "square.grid.2x2")

    /// Every layout, the default first.
    static let all = [list, grid]

    /// Where the person's choice is remembered, for every Space and window.
    static let storageKey = "crest.library.layout"

    // MARK: - Variables

    let rawValue: String
    let title: LocalizedStringResource
    /// The action that puts the list in this layout.
    let showTitle: LocalizedStringResource
    let systemImage: String

    var id: String { rawValue }

    /// The layout a switch from this one leads to.
    var other: BrowserUtilityListLayout {
        Self.all.first { $0 != self } ?? self
    }

    // MARK: - Initializers

    private init(
        name: String, title: LocalizedStringResource, showTitle: LocalizedStringResource, systemImage: String
    ) {
        rawValue = name
        self.title = title
        self.showTitle = showTitle
        self.systemImage = systemImage
    }

    init?(rawValue: String) {
        guard let layout = Self.all.first(where: { $0.rawValue == rawValue }) else { return nil }
        self = layout
    }

    // MARK: - Actions - Equality

    static func == (lhs: BrowserUtilityListLayout, rhs: BrowserUtilityListLayout) -> Bool {
        lhs.rawValue == rhs.rawValue
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(rawValue)
    }
}
