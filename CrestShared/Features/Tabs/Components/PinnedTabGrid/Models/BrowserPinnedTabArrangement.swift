import SwiftUI

/// How a piece of the layout stands the pinned tabs: in the sidebar's grid,
/// spread over the rows the piece takes down a side, or in one line, a cell
/// each, as a bar, a row across a side or a rail holds them. The tiles are
/// the sidebar's own however they stand, and drawing and dropping read the
/// same arrangement.
struct BrowserPinnedTabArrangement: Equatable, Sendable {
    // MARK: - Types

    /// One line of tiles: each takes a cell of it, as a button there does,
    /// and the tiles stand a cell's gap apart, across or down.
    struct Run: Equatable, Sendable {
        /// Whether the tiles run across, in one row, or down, in one column.
        let isAcross: Bool
        /// A tile's size: one cell of the line.
        let tile: CGSize
        /// The room between two tiles.
        let spacing: CGFloat
        /// How round a tile's corners are: a plate's, as the line's buttons are.
        let cornerRadius: CGFloat

        /// How far `count` tiles reach along the line.
        func length(of count: Int) -> CGFloat {
            let extent = isAcross ? tile.width : tile.height
            return CGFloat(count) * extent + CGFloat(max(0, count - 1)) * spacing
        }
    }

    // MARK: - Static Variables

    /// The sidebar's own grid, its rows as the pins' layout makes them.
    static let grid = BrowserPinnedTabArrangement()

    // MARK: - Variables

    /// The line the tiles stand in, or nil for rows.
    var run: Run?
    /// The rows a piece down a side spreads its pins over, or nil for as
    /// many as the pins' layout makes.
    var rows: Int?

    // MARK: - Actions - Layout

    /// `layout` with its tiles standing so.
    func arranging(_ layout: BrowserPinnedTabReorderLayout) -> BrowserPinnedTabReorderLayout {
        var value = layout
        value.rows = rows
        if let run {
            value.run = run
            value.fillsLastRow = false
            value.tileHeight = run.tile.height
            value.tileSpacing = run.spacing
        }
        return value
    }
}

extension EnvironmentValues {
    /// How the pinned tabs stand here.
    @Entry var browserPinnedTabArrangement = BrowserPinnedTabArrangement.grid
}
