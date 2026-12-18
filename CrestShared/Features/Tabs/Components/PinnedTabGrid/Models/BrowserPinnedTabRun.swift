import SwiftUI

/// Pinned tabs laid in one line, as a bar, a row across a side or a rail
/// holds them: each tile takes a cell of the line, as a button there does,
/// and the tiles stand a cell's gap apart, across or down. The tiles are the
/// sidebar's own, only laid out otherwise.
///
/// Where the environment holds none, the tiles stand in the sidebar's grid.
struct BrowserPinnedTabRun: Equatable {
    // MARK: - Variables

    /// Whether the tiles run across, in one row, or down, in one column.
    let isAcross: Bool
    /// A tile's size: one cell of the line.
    let tile: CGSize
    /// The room between two tiles.
    let spacing: CGFloat
    /// How round a tile's corners are: a plate's, as the line's buttons are.
    let cornerRadius: CGFloat

    // MARK: - Actions - Layout

    /// How far `count` tiles reach along the line.
    func length(of count: Int) -> CGFloat {
        let extent = isAcross ? tile.width : tile.height
        return CGFloat(count) * extent + CGFloat(max(0, count - 1)) * spacing
    }
}

extension EnvironmentValues {
    /// The line the pinned tabs stand in, or nil for the sidebar's grid.
    @Entry var browserPinnedTabRun: BrowserPinnedTabRun? = nil
}
