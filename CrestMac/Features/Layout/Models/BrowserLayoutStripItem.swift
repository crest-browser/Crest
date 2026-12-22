import Foundation

/// One entry of the open tabs across a bar, as the strip draws it: a tab, a
/// folder with what its band shows while it stands open, or a split; and the
/// entry the core shares the strip's room among, `LayoutStripEntry`.
struct BrowserLayoutStripItem: Identifiable, Equatable {
    // MARK: - Variables

    let row: SidebarRow
    /// What an open folder shows on its band, in order.
    let items: [BrowserLayoutStripItem]
    /// Whether a folder stands open, its tabs in the row.
    let isOpen: Bool
    /// The entry the core fits the strip's room to.
    let entry: LayoutStripEntry

    var id: UUID { row.id }

    // MARK: - Actions - Making

    /// A tab's own chip.
    static func tab(_ row: SidebarRow) -> Self {
        Self(row: row, items: [], isOpen: false, entry: .layoutStripTab(LayoutStripTab()))
    }

    /// A folder's heading, `titledWidth` wide with its name, and what its
    /// band shows while it stands open.
    static func folder(_ row: SidebarRow, items: [Self], isOpen: Bool, titledWidth: CGFloat) -> Self {
        let shown = isOpen ? items : []
        let folder = LayoutStripFolder(
            id: row.id, titledWidth: Double(titledWidth), isOpen: isOpen, items: shown.map(\.entry))
        return Self(row: row, items: shown, isOpen: isOpen, entry: .layoutStripFolder(folder))
    }

    /// A split's outline, its stacked icons and its tabs.
    static func split(_ row: SidebarRow, isCollapsed: Bool) -> Self {
        let split = LayoutStripSplit(tabs: row.members.count, isCollapsed: isCollapsed)
        return Self(row: row, items: [], isOpen: false, entry: .layoutStripSplit(split))
    }

    // MARK: - Actions - Reading

    /// Whether the entry is the chip `id` or shows it on its band.
    func holds(_ id: UUID) -> Bool {
        self.id == id || items.contains { $0.holds(id) }
    }
}
