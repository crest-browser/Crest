import SwiftUI

/// How a piece of the layout stands the pinned tabs: in the sidebar's grid,
/// as many rows as the pins need up to the rows its size holds, or in one
/// line, a cell each, as a bar, a row across a side or a rail holds them.
/// The tiles are the sidebar's own however they stand, and drawing and
/// dropping read the same arrangement.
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

    /// How many cells of a line across the drop zone takes, where a piece
    /// with no pins opens it for a carried tab.
    static let dropZoneCells = 3

    // MARK: - Variables

    /// The line the tiles stand in, or nil for rows.
    var run: Run?
    /// How much the piece holds: rows of the grid down a side, or cells of
    /// a line; nil where it holds any number.
    var holds: Int?
    /// Whether the piece stands at its whole size, a place showing for each
    /// pin it has room for that no pin fills, as the layout editor draws it.
    var showsPlaces = false

    // MARK: - Actions - Layout

    /// How many cells a line stands `pins` in: one for each, as many as it
    /// holds besides while it shows its places, and the drop zone's while
    /// a tab is carried to a piece with none. Pins from before the piece
    /// was made smaller take a cell each still.
    func cells(for pins: Int, carryingTab: Bool) -> Int {
        if showsPlaces { return max(pins, holds ?? 0) }
        if pins == 0, carryingTab { return run?.isAcross == false ? 1 : Self.dropZoneCells }
        return pins
    }

    /// `layout` with its tiles standing so.
    func arranging(_ layout: BrowserPinnedTabReorderLayout) -> BrowserPinnedTabReorderLayout {
        var value = layout
        value.holds = holds
        value.showsPlaces = showsPlaces
        if showsPlaces { value.fillsLastRow = false }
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
