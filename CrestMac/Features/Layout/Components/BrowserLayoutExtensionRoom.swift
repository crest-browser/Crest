import SwiftUI

/// The room the editor draws the pinned extensions in: every cell of the
/// piece's size, whatever the shown Space pins. A line across a bar, rows
/// down a side as wide as it is given, and one cell under another down a
/// rail, as the window stands them.
struct BrowserLayoutExtensionRoom: Layout {
    // MARK: - Variables

    /// How the pins stand in room as wide as given.
    let arrangement: (CGFloat?) -> BrowserPinnedExtensionArrangement
    /// The piece's size: its cells along a line, or its rows where its
    /// cells wrap.
    let units: Int

    // MARK: - Actions - Geometry

    /// How many cells the room has `width` wide: as many as each of its
    /// units holds, a row's where they wrap and a line's column otherwise.
    func cells(width: CGFloat?) -> Int {
        let arrangement = arrangement(width)
        return max(1, units) * (arrangement.wraps ? arrangement.columns(for: 1, width: width) : arrangement.lines)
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
