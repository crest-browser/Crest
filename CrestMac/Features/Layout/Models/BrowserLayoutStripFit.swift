import CoreGraphics
import Foundation

/// How the open tabs across a bar share its room. Every tab's chip takes an
/// equal share, 220 pt at most; under 60 pt the titles go and each chip is
/// its favicon, and 36 pt is the least, past which the strip scrolls. A
/// folder's chip fits its name, a split leads its tabs with its stacked
/// icons inside its outline, and an open folder's tabs follow it on its band,
/// sharing the room like any others.
struct BrowserLayoutStripFit: Equatable {
    // MARK: - Types

    /// One entry of the strip: a tab, a folder with what it shows while open,
    /// or a split.
    struct Entry: Identifiable, Equatable {
        let row: SidebarRow
        /// What an open folder shows on its band, in order.
        let items: [Entry]
        /// Whether a folder stands open, its tabs in the row.
        let isOpen: Bool
        /// Whether a split stands collapsed to its tabs' favicons.
        let isCollapsed: Bool
        /// How wide a folder's chip draws with its name, or nil for a chip
        /// that takes a share.
        let titledWidth: CGFloat?

        var id: UUID { row.id }

        /// A tab's own chip, which takes a share.
        static func tab(_ row: SidebarRow) -> Self {
            Self(row: row, items: [], isOpen: false, isCollapsed: false, titledWidth: nil)
        }

        /// A folder's chip, `titledWidth` wide with its name, and what it
        /// shows on its band while open.
        static func folder(_ row: SidebarRow, items: [Entry], isOpen: Bool, titledWidth: CGFloat) -> Self {
            Self(row: row, items: isOpen ? items : [], isOpen: isOpen, isCollapsed: false, titledWidth: titledWidth)
        }

        /// A split's outline, its stacked icons and its tabs.
        static func split(_ row: SidebarRow, isCollapsed: Bool) -> Self {
            Self(row: row, items: [], isOpen: false, isCollapsed: isCollapsed, titledWidth: nil)
        }

        /// Whether the entry is the chip `id` or shows it on its band.
        func holds(_ id: UUID) -> Bool {
            self.id == id || items.contains { $0.holds(id) }
        }

        /// How many chips of the entry take a share.
        var shareCount: Int {
            if row.kind == .folder { return items.reduce(0) { $0 + $1.shareCount } }
            if row.kind == .split { return isCollapsed ? 0 : row.members.count }
            return 1
        }

        /// How wide the entry draws besides the chips that take a share.
        func fixedWidth(showsTitles: Bool) -> CGFloat {
            let gap = BrowserLayoutStripFit.gap
            let least = BrowserLayoutStripFit.minimumShare
            let band = 2 * BrowserLayoutStripFit.bandPadding
            if row.kind == .folder {
                let chip = showsTitles ? titledWidth ?? least : least
                guard isOpen else { return chip }
                guard !items.isEmpty else { return chip + band }
                return chip + band + gap + BrowserLayoutStripFit.fixedWidth(of: items, showsTitles: showsTitles)
            }
            if row.kind == .split {
                let members = CGFloat(row.members.count)
                return band + least + gap * members + (isCollapsed ? least * members : 0)
            }
            return 0
        }
    }

    // MARK: - Static Variables

    /// The widest a tab's chip gets.
    static let maximumShare: CGFloat = 220
    /// The narrowest a chip keeps its title at.
    static let titleShare: CGFloat = 60
    /// The narrowest a chip gets before the strip scrolls; a favicon chip,
    /// a split's stacked icons and a narrow folder's symbol are this wide.
    static let minimumShare: CGFloat = 36
    /// The widest a folder's chip gets with its name.
    static let folderMaximumWidth: CGFloat = 160
    /// The room between two chips.
    static let gap = BrowserLayoutPlan.gutter
    /// How far a folder's band and a split's outline hold their chips in.
    static let bandPadding: CGFloat = 2

    // MARK: - Variables

    /// How wide each chip that takes a share draws.
    let share: CGFloat
    /// Whether the chips show their titles.
    let showsTitles: Bool

    // MARK: - Initializers

    /// The fit of `entries` in `room`: the widest equal share with titles,
    /// and once that falls under the title's least, the widest share of
    /// favicons, never under the least a chip gets.
    static func solve(_ entries: [Entry], room: CGFloat) -> Self {
        let count = entries.reduce(0) { $0 + $1.shareCount }
        guard count > 0 else { return Self(share: maximumShare, showsTitles: true) }
        let titled = (room - fixedWidth(of: entries, showsTitles: true)) / CGFloat(count)
        if titled >= titleShare {
            return Self(share: min(maximumShare, titled.rounded(.down)), showsTitles: true)
        }
        let compact = (room - fixedWidth(of: entries, showsTitles: false)) / CGFloat(count)
        return Self(share: max(minimumShare, min(titleShare - 1, compact.rounded(.down))), showsTitles: false)
    }

    // MARK: - Actions - Measuring

    /// How wide `entries` draw in a row besides their shares, the gaps
    /// between them included.
    static func fixedWidth(of entries: [Entry], showsTitles: Bool) -> CGFloat {
        let gaps = CGFloat(max(0, entries.count - 1)) * gap
        return entries.reduce(gaps) { $0 + $1.fixedWidth(showsTitles: showsTitles) }
    }
}
