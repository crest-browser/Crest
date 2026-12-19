import Foundation

/// How a layout arranges its pieces, without the identities the core gives
/// them or the exact widths of its sides: its regions, each a rail or wide,
/// what each holds in order, and who holds each corner. Two layouts that
/// place the same pieces alike arrange alike, as a preset does the layout it
/// made until a piece moves.
struct BrowserLayoutArrangement: Equatable {
    // MARK: - Types

    private indirect enum Item: Equatable {
        case piece(kind: Int, units: Int, grows: Bool)
        case row([Item])
        case kept
    }

    private struct Region: Equatable {
        let edge: Int
        let isWide: Bool
        let autoHides: Bool
        let hidesWithSidebar: Bool
        let items: [Item]
    }

    private struct Corner: Equatable {
        let corner: Int
        let owner: Int
        let items: [Item]
    }

    // MARK: - Variables

    private let regions: [Region]
    private let corners: [Corner]

    // MARK: - Initializers

    init(_ layout: DeviceLayout) {
        regions = layout.regions.map { region in
            Region(
                edge: region.edge.tag, isWide: region.extent > Double(LayoutEdge.railMaximumWidth),
                autoHides: region.autoHides, hidesWithSidebar: region.hidesWithSidebar,
                items: region.items.map(Self.item))
        }
        corners = layout.corners.map { corner in
            Corner(corner: corner.corner.tag, owner: corner.owner.tag, items: corner.items.map(Self.item))
        }
    }

    // MARK: - Actions - Reading

    private static func item(_ item: LayoutItem) -> Item {
        switch item {
        case .layoutPiece(let piece): .piece(kind: piece.kind.tag, units: piece.units, grows: piece.grows)
        case .layoutRow(let row): .row(row.items.map(Self.item))
        case .layoutKeptItem: .kept
        }
    }
}
