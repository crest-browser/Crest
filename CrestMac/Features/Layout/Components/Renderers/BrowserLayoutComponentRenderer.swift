import SwiftUI

// MARK: - Types

/// What a component's renderer draws within: the piece, how it stands where
/// it is placed, the window it draws in, and what its host measures of the
/// room the piece takes.
struct BrowserLayoutComponentSlot {
    let piece: LayoutPiece
    let form: BrowserLayoutPieceForm
    let context: BrowserLayoutPieceContext
    /// The columns the piece stands on: its side's, or the sidebar's carried
    /// across a bar.
    let grid: BrowserLayoutGrid
    /// The plate a control's button fills: its columns across a row or a
    /// bar, a cell tall, and a cell down a rail.
    let plate: CGSize
    /// How many rows of cells the piece's pins stand in across a bar: both
    /// of a two-row bar's where it takes them, and one anywhere else.
    let lines: Int
    /// Whether the piece takes both rows of a two-row bar.
    let spansRows: Bool
}

/// Draws one kind of a layout's pieces: its content within the slot its host
/// gives it, in the form it stands in there, and what that content does when
/// it is used. The host sizes and frames the piece, so a renderer draws only
/// what fills it. ``BrowserLayoutComponentRegistry`` names the renderer of
/// each role.
protocol BrowserLayoutComponentRenderer: View {
    /// The renderer of the piece `slot` holds.
    init(slot: BrowserLayoutComponentSlot)
}
