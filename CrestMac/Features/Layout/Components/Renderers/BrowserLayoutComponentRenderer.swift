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

/// A piece a row folded into its More menu: its kind, the window its row
/// stands in, and the window's commands a button runs.
struct BrowserLayoutFoldedPiece {
    let kind: LayoutPieceKind
    let context: BrowserLayoutPieceContext
    let commands: BrowserWindowCommands?
    let reduceMotion: Bool

    var title: String { String(localized: kind.title) }
}

/// A component as the editor's tray shows it: its kind, the window it
/// draws in and the room its tile gives it.
struct BrowserLayoutComponentPicture {
    // MARK: - Variables

    let kind: LayoutPieceKind
    let pieces: BrowserLayoutPieceContext
    /// How wide the tile the picture stands in is.
    let room: CGFloat

    /// The columns the component stands on across a bar.
    @MainActor var grid: BrowserLayoutGrid { .standard }

    /// The component across a bar as a piece starts: at the size it starts
    /// at, or the most columns the tile holds where that is fewer, and
    /// never fewer than its least.
    @MainActor var sample: LayoutPiece {
        LayoutPiece(
            id: UUID(uuid: UUID_NULL), kind: kind, units: units, grows: false, breadth: 0, weight: 1, holds: nil,
            lead: 0)
    }

    /// How wide the component draws across a bar before it is fitted into
    /// the tile.
    @MainActor var width: CGFloat { grid.span(units) }

    /// How many columns the sample takes.
    @MainActor private var units: Int {
        guard let span = kind.bar ?? kind.side else { return kind.controlUnits ?? 1 }
        let fits = Int((room + grid.gap) / grid.pitch)
        return min(span.standard, max(span.minimum, fits))
    }
}

/// One kind of a layout's pieces as the Mac draws it. The core sizes,
/// resizes and moves every piece; a renderer draws its content within the
/// slot its host gives it, in the form it stands in there, does what that
/// content does when it is used, and says what the component adds outside a
/// placed piece: its own settings, what a row's More menu does for it, its
/// picture in the editor's tray and its mark in a preset's picture. A
/// component with nothing of one of these leaves it to the defaults.
/// ``BrowserLayoutComponentRegistry`` names the renderer of each role.
protocol BrowserLayoutComponentRenderer: View {
    associatedtype Settings: View = EmptyView
    associatedtype FoldedItem: View = EmptyView
    associatedtype Picture: View = BrowserLayoutComponentSample
    associatedtype RowMark: View = BrowserLayoutDiagramDot
    associatedtype ColumnMark: View = BrowserLayoutDiagramLine

    /// The group the editor's tray offers the component in, or nil for one
    /// it doesn't offer, as the window keeps it where it is.
    @MainActor static var traySection: BrowserLayoutTraySection? { get }

    /// The renderer of the piece `slot` holds.
    init(slot: BrowserLayoutComponentSlot)

    /// The piece's own settings in the editor's column, under its size.
    @ViewBuilder static func settings(_ editing: BrowserLayoutPieceSettings) -> Settings

    /// What a row's More menu does for a folded piece of the component.
    @ViewBuilder static func foldedItem(_ folded: BrowserLayoutFoldedPiece) -> FoldedItem

    /// The component in the editor's tray, as it looks across a bar.
    @ViewBuilder static func picture(_ picture: BrowserLayoutComponentPicture) -> Picture

    /// The component's mark across a row of a preset's picture.
    @ViewBuilder static func rowMark() -> RowMark

    /// The component's mark down a wide side of a preset's picture.
    @ViewBuilder static func columnMark() -> ColumnMark
}

extension BrowserLayoutComponentRenderer where Settings == EmptyView {
    /// No settings of its own.
    static func settings(_ editing: BrowserLayoutPieceSettings) -> EmptyView { EmptyView() }
}

extension BrowserLayoutComponentRenderer where FoldedItem == EmptyView {
    /// Nothing to do from a menu.
    static func foldedItem(_ folded: BrowserLayoutFoldedPiece) -> EmptyView { EmptyView() }
}

extension BrowserLayoutComponentRenderer where Picture == BrowserLayoutComponentSample {
    /// The component as it draws across a bar.
    static func picture(_ picture: BrowserLayoutComponentPicture) -> BrowserLayoutComponentSample {
        BrowserLayoutComponentSample(picture: picture)
    }
}

extension BrowserLayoutComponentRenderer where RowMark == BrowserLayoutDiagramDot {
    /// A dot, as a button's.
    static func rowMark() -> BrowserLayoutDiagramDot { BrowserLayoutDiagramDot() }
}

extension BrowserLayoutComponentRenderer where ColumnMark == BrowserLayoutDiagramLine {
    /// A line across the side.
    static func columnMark() -> BrowserLayoutDiagramLine { BrowserLayoutDiagramLine() }
}
