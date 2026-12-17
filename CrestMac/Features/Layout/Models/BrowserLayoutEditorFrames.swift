import SwiftUI

/// Where the editor last saw each piece and row, in its own coordinates.
struct BrowserLayoutEditorFrames {
    // MARK: - Variables

    var pieces: [UUID: CGRect] = [:]
    var rows: [UUID: CGRect] = [:]

    // MARK: - Actions - Reading

    /// The frame of a side's top-level item: its row's or its piece's.
    @MainActor
    func item(_ item: LayoutItem) -> CGRect? {
        if let row = BrowserLayoutPlan.row(item) { return rows[row.id] }
        return BrowserLayoutPlan.piece(item).flatMap { pieces[$0.id] }
    }
}
