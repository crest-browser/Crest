import SwiftUI

extension BrowserLayoutPlan {
    /// A bar along the page's top or bottom: its rows, each a field tall,
    /// their cells a side's inset apart, in a row's band.
    struct Bar {
        /// A two-row bar's rows with the pieces that take both of them
        /// standing beside the rows, at the start and the end.
        struct Split {
            let leading: [LayoutPiece]
            let rows: [LayoutRow]
            let trailing: [LayoutPiece]
        }

        let region: LayoutRegion
        let rows: [LayoutRow]
        /// The rows the core stands the bar's pieces in, where it has placed
        /// the window.
        var placedLines: [LayoutRow]?
        /// Whether the bar hides for now, with the sidebar or for the page
        /// only, and whether it hides until the pointer reaches its edge, as
        /// the core places the window.
        var isConcealed = false
        var hides = false
        /// The window's buttons and the sidebar's button that the window's
        /// corner holds at the bar's start, lent from the head of the sidebar
        /// along that edge. They stand still as the sidebar comes and goes,
        /// and the bar's own pieces move up beside them.
        var lead: [LayoutPiece] = []

        /// The rows the bar stands, a wrapped row's second among them.
        var rowCount: Int {
            lines.count
        }

        /// The rows the bar stands its pieces in: its own, or its one row in
        /// two where the window is too narrow for it, as the core places
        /// them.
        var lines: [LayoutRow] {
            placedLines ?? rows
        }

        var height: CGFloat {
            BrowserLayoutPlan.barHeight(rows: rowCount)
        }

        /// How far presses reach the bar from its edge: all of it, unless
        /// it hides until pointed at and is hidden.
        func reach(revealed: Bool) -> CGFloat {
            hides && !revealed ? BrowserLayoutPlan.revealStrip : height
        }

        /// `rows`, the bar's own or as they wrap, split around the pieces
        /// that take both rows: the run of them that starts the first row,
        /// and the run that ends it. Only a bar of two rows of its own has
        /// them; anywhere else they stand in their row.
        @MainActor func split(_ rows: [LayoutRow]) -> Split {
            guard self.rows.count == LayoutEdge.maximumBarRows, let first = rows.first else {
                return Split(leading: [], rows: rows, trailing: [])
            }
            func spanning(_ item: LayoutItem) -> Bool {
                BrowserLayoutPlan.piece(item).map(BrowserLayoutPlan.spansRows) ?? false
            }
            let leading = first.items.prefix(while: spanning)
            let rest = first.items.dropFirst(leading.count)
            let trailing = rest.reversed().prefix(while: spanning).reversed()
            let middle = rest.dropLast(trailing.count)
            return Split(
                leading: leading.compactMap(BrowserLayoutPlan.piece),
                rows: [LayoutRow(id: first.id, items: Array(middle))] + rows.dropFirst(),
                trailing: trailing.compactMap(BrowserLayoutPlan.piece))
        }

        /// Whether the bar starts with the window's buttons, its own or
        /// the ones its corner holds.
        @MainActor var holdsWindowButtons: Bool {
            lead.contains { $0.kind == .windowButtons } || BrowserLayoutPlan.startsWithWindowButtons(region.items)
        }

        @MainActor init(region: LayoutRegion) {
            self.region = region
            rows = region.items.compactMap(BrowserLayoutPlan.row)
        }
    }
}
