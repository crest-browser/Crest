import SwiftUI

extension BrowserLayoutPlan {
    // MARK: - Actions - Items

    /// Every piece `item` is or holds.
    @MainActor static func pieces(in item: LayoutItem) -> [LayoutPiece] {
        item.visit(with: PieceCollector())
    }

    @MainActor static func bar(in layout: DeviceLayout, edge: LayoutEdge) -> Bar? {
        guard let region = layout.regions.first(where: { $0.edge == edge }), region.extent > 0 else { return nil }
        let bar = Bar(region: region)
        return bar.rows.isEmpty ? nil : bar
    }

    @MainActor static func spacePiece(_ item: LayoutItem) -> LayoutPiece? {
        piece(item).flatMap { $0.kind.isPerSpace ? $0 : nil }
    }

    /// The piece `item` is, when it is one.
    @MainActor static func piece(_ item: LayoutItem) -> LayoutPiece? {
        item.visit(with: PieceReader())
    }

    /// The row `item` is, when it is one.
    @MainActor static func row(_ item: LayoutItem) -> LayoutRow? {
        item.visit(with: RowReader())
    }

    @MainActor static func startsWithWindowButtons(_ items: [LayoutItem]) -> Bool {
        guard let first = items.first, let row = row(first), let lead = row.items.first else { return false }
        return pieces(in: lead).first?.kind == .windowButtons
    }

    /// An item with the identity it keeps wherever it moves, so a list of
    /// them animates each item to its new place.
    struct Placed: Identifiable {
        let item: LayoutItem
        let id: UUID
    }

    /// The identity `item` keeps wherever it moves.
    @MainActor static func identity(_ item: LayoutItem) -> UUID {
        item.visit(with: IdentityReader())
    }

    /// `items`, each with its identity.
    @MainActor static func placed(_ items: [LayoutItem]) -> [Placed] {
        items.map { Placed(item: $0, id: identity($0)) }
    }

    /// Items that stand side by side across a wide side, each over the
    /// columns it takes.
    struct Line: Identifiable {
        /// An item of the line: the first of the side's columns it stands
        /// over, counting from zero, and how many it takes, and, where the
        /// core stood it, how tall it stands and whether it grows.
        struct Place: Identifiable {
            let item: LayoutItem
            let id: UUID
            let first: Int
            let columns: Int
            var height: CGFloat = 0
            var grows = false
        }

        let places: [Place]
        /// The share of what a wide side has left the line takes beside the
        /// other lines that grow.
        var weight = 1
        /// Whether the line is a row's band across the side, which keeps the
        /// room round its cells itself.
        var isBand = false

        var id: UUID { places[0].id }

        /// Whether the line is one item across the side's whole width, as
        /// every line was before pieces took part of it.
        func isWhole(of columns: Int) -> Bool {
            places.count == 1 && places[0].first == 0 && places[0].columns >= columns
        }
    }

    /// `items` down a side `columns` columns across, in lines, as `core`
    /// lines them: each alone down a rail, and down a wide side, the pieces
    /// narrower than it beside one another over its columns. Without the
    /// core, each stands on a line of its own.
    @MainActor static func lines(of items: [LayoutItem], columns: Int, inRail: Bool, core: CrestCore?) -> [Line] {
        let byID = Dictionary(items.map { (identity($0), $0) }, uniquingKeysWith: { first, _ in first })
        guard let core, let lined = try? core.query(LineSide(items: items, columns: columns, inRail: inRail)) else {
            return items.map { Line(places: [.init(item: $0, id: identity($0), first: 0, columns: columns)]) }
        }
        return lined.lines.compactMap { line in
            let places: [Line.Place] = line.places.compactMap { place in
                byID[place.itemID].map { .init(item: $0, id: place.itemID, first: place.first, columns: place.columns) }
            }
            return places.isEmpty ? nil : Line(places: places, weight: line.weight, isBand: line.isBand)
        }
    }

    // MARK: - Types - Visitors

    @MainActor
    private struct IdentityReader: LayoutItemVisitor {
        func layoutKeptItem(_ value: LayoutKeptItem) -> UUID { value.id }
        func layoutPiece(_ value: LayoutPiece) -> UUID { value.id }
        func layoutRow(_ value: LayoutRow) -> UUID { value.id }
    }

    @MainActor
    private struct PieceCollector: LayoutItemVisitor {
        func layoutKeptItem(_ value: LayoutKeptItem) -> [LayoutPiece] { [] }
        func layoutPiece(_ value: LayoutPiece) -> [LayoutPiece] { [value] }
        func layoutRow(_ value: LayoutRow) -> [LayoutPiece] { value.items.flatMap { $0.visit(with: self) } }
    }

    @MainActor
    private struct PieceReader: LayoutItemVisitor {
        func layoutKeptItem(_ value: LayoutKeptItem) -> LayoutPiece? { nil }
        func layoutPiece(_ value: LayoutPiece) -> LayoutPiece? { value }
        func layoutRow(_ value: LayoutRow) -> LayoutPiece? { nil }
    }

    @MainActor
    private struct RowReader: LayoutItemVisitor {
        func layoutKeptItem(_ value: LayoutKeptItem) -> LayoutRow? { nil }
        func layoutPiece(_ value: LayoutPiece) -> LayoutRow? { nil }
        func layoutRow(_ value: LayoutRow) -> LayoutRow? { value }
    }
}
