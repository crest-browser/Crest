import SwiftUI

/// The room the editor draws the pinned extensions in: as many cells as the
/// piece's size keeps, or as the shown Space's pins take where they outrun
/// it. A line across a bar, rows down a side as wide as it is given, and one
/// cell under another down a rail, as the window stands them.
struct BrowserLayoutExtensionRoom: Layout {
    // MARK: - Variables

    /// How the pins stand in room as wide as given.
    let arrangement: (CGFloat?) -> BrowserPinnedExtensionArrangement
    /// The piece's size: its cells along a line, or its rows where its
    /// cells wrap.
    let holds: Int
    let pins: Int

    // MARK: - Actions - Geometry

    /// How many cells the room has `width` wide: a line's as many as it
    /// holds or its pins take, in each of its rows, and where they wrap,
    /// every cell of as many rows as it holds or its pins fill.
    func cells(width: CGFloat?) -> Int {
        let arrangement = arrangement(width)
        guard arrangement.wraps else { return arrangement.columns(for: pins, width: nil) * arrangement.lines }
        let columns = arrangement.columns(for: 1, width: width)
        return columns * max(1, holds, (pins + columns - 1) / columns)
    }

    // MARK: - Actions - Layout

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrangement(proposal.width).size(of: cells(width: proposal.width), width: proposal.width)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}
