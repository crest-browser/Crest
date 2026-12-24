import SwiftUI

extension BrowserLayoutPlan {
    /// One side of the window, in the order it draws: what stands above the
    /// Space's own pieces, the Space's own pieces with whatever stands among
    /// them, which page with the Space, and what stands below them.
    struct Side {
        let region: LayoutRegion
        let edge: HorizontalEdge
        /// What stands above the Space's own pieces.
        private(set) var head: [LayoutItem] = []
        /// The Space's own pieces and what stands among them, in order, from
        /// the first of them to the last.
        private(set) var spaceItems: [LayoutItem] = []
        /// The pieces that belong to the shown Space, in order: its pinned
        /// extensions, its pinned tabs and its open tabs, which its title
        /// heads.
        private(set) var spacePieces: [LayoutPiece] = []
        /// What stands below the Space's own pieces.
        private(set) var foot: [LayoutItem] = []

        /// Whether the side was given less room than its rows need, so it
        /// draws as a rail whatever width it keeps.
        private(set) var isNarrowed = false
        /// Whether the side hides for now, with the sidebar or for the page
        /// only, and whether it hides until the pointer reaches its edge, as
        /// the core places the window.
        var isConcealed = false
        var hides = false
        /// The pieces the side gives a top bar whenever it hides, as the
        /// core places the window.
        var lends: [LayoutPiece] = []
        /// Whether the side's first row stands past what the top bar holds
        /// in the window's corner, wherever the side reaches the window's
        /// top, as the core places the window.
        var headStandsPastCorner = false

        /// Whether the side draws as a narrow rail of icons.
        var isRail: Bool {
            isNarrowed || region.extent <= Double(LayoutEdge.railMaximumWidth)
        }

        /// The side drawn as a rail, for room too narrow for its rows.
        var narrowed: Side {
            var side = self
            side.isNarrowed = true
            return side
        }

        /// Whether the side starts with a row of buttons across it.
        @MainActor var startsWithRow: Bool {
            region.items.first.flatMap(BrowserLayoutPlan.row) != nil
        }

        /// Whether the side starts with the window's buttons.
        @MainActor var holdsWindowButtons: Bool {
            BrowserLayoutPlan.startsWithWindowButtons(region.items)
        }

        /// Whether the side, holding the Space pager, mounts it: wide, with
        /// pieces of the Space's own to page. Library and Downloads open in it.
        var mountsPager: Bool {
            !isRail && !spacePieces.isEmpty
        }

        /// Whether the side holds the Space's open tabs.
        var holdsOpenTabs: Bool {
            spacePieces.contains { $0.kind == .openTabs }
        }

        /// The side `region` stands, with its items in lines as `core`
        /// lines them, or each on a line of its own without one.
        @MainActor init(region: LayoutRegion, core: CrestCore?) {
            self.region = region
            edge = region.edge == .trailing ? .trailing : .leading
            split(by: core)
        }

        /// Splits the side's items round the Space's own pieces, as `core`
        /// lines them: what stands among them stays among them, and pages
        /// with the Space, as does what stands beside them across a wide
        /// side.
        @MainActor mutating func split(by core: CrestCore?) {
            let pieces = region.items.map(BrowserLayoutPlan.spacePiece)
            spacePieces = pieces.compactMap { $0 }
            guard var first = pieces.firstIndex(where: { $0 != nil }), var last = pieces.lastIndex(where: { $0 != nil })
            else {
                head = region.items
                spaceItems = []
                foot = []
                return
            }
            if !isRail {
                let columns = BrowserLayoutGrid(width: CGFloat(region.extent)).count
                var start = 0
                for line in BrowserLayoutPlan.lines(of: region.items, columns: columns, inRail: false, core: core) {
                    let end = start + line.places.count - 1
                    if (start...end).contains(first) { first = start }
                    if (start...end).contains(last) { last = end }
                    start = end + 1
                }
            }
            head = Array(region.items[..<first])
            spaceItems = Array(region.items[first...last])
            foot = Array(region.items[(last + 1)...])
        }
    }
}
