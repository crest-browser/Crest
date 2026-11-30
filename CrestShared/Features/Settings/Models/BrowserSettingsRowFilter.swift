import SwiftUI

/// Which rows a part of a settings page shows: the rows on the page itself,
/// or, inside a folded part such as More Customization, the rows that live
/// there.
///
/// A page sets ``page`` around everything it draws and a
/// ``BrowserSettingsDisclosureRegion`` sets its own filter inside it, so a
/// group drawn in both places shows each row once, where the row says it
/// lives.
struct BrowserSettingsRowFilter: Equatable, Sendable {
    // MARK: - Static Variables

    /// Every row, outside any settings page.
    static let everything = BrowserSettingsRowFilter(showsEverything: true, disclosure: nil)
    /// The rows on the page itself.
    static let page = BrowserSettingsRowFilter(showsEverything: false, disclosure: nil)

    // MARK: - Variables

    private let showsEverything: Bool
    /// The folded part of the page being drawn, or nil on the page itself.
    let disclosure: BrowserSettingsDisclosure?

    // MARK: - Initializers

    private init(showsEverything: Bool, disclosure: BrowserSettingsDisclosure?) {
        self.showsEverything = showsEverything
        self.disclosure = disclosure
    }

    /// The rows that live in `disclosure`.
    static func inside(_ disclosure: BrowserSettingsDisclosure) -> BrowserSettingsRowFilter {
        BrowserSettingsRowFilter(showsEverything: false, disclosure: disclosure)
    }

    /// Whether this is a folded part of the page, holding only the rows that
    /// live there.
    var isFolded: Bool { disclosure != nil }

    // MARK: - Actions - Filtering

    /// Whether this part of the page shows `row`.
    func shows(_ row: BrowserSettingsRow) -> Bool {
        showsEverything || row.disclosure == disclosure
    }

    /// The resettable settings of the rows this part of the page shows, in
    /// order, which a group's Reset puts back and which say whether the group
    /// shows at all.
    func settings(_ rows: [(BrowserSettingsRow, CrestResettableSetting)]) -> [CrestResettableSetting] {
        rows.filter { shows($0.0) }.map(\.1)
    }
}

extension EnvironmentValues {
    @Entry var browserSettingsRowFilter = BrowserSettingsRowFilter.everything
    /// The section whose slot is drawing, which every row inside it must be
    /// listed by.
    @Entry var browserSettingsDrawnSection: BrowserSettingsSection? = nil
}

extension View {
    /// Draws this view as `row` of the section around it: only where the
    /// part of the page being drawn holds the row. In Debug, a row its
    /// section doesn't list fails, as it would be missing from search.
    func settingsRow(_ row: BrowserSettingsRow) -> some View {
        modifier(BrowserSettingsRowVisibility(row: row))
    }
}

private struct BrowserSettingsRowVisibility: ViewModifier {
    let row: BrowserSettingsRow
    @Environment(\.browserSettingsRowFilter) private var filter
    @Environment(\.browserSettingsDrawnSection) private var section

    @ViewBuilder func body(content: Content) -> some View {
        let _ = assert(
            section?.lists(row) ?? true,
            "Settings row \(row.name) is drawn in section \(section?.name ?? "") that doesn't list it")
        if filter.shows(row) {
            content
        }
    }
}
