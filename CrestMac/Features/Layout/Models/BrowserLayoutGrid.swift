import SwiftUI

/// The columns a sidebar stands on, as the core measures them: as many as
/// its width holds at the width a column is designed with, each stretched so
/// they share the width exactly, the person's spacing apart and a side's
/// inset from its edges.
///
/// Every button across a side stands in a column of its own, the window's
/// buttons in two, and a bar carries its sidebar's columns across the page
/// as they are rather than stretching them to its own length.
struct BrowserLayoutGrid: Equatable, Sendable {
    // MARK: - Static Variables

    /// The room from a side's first and last columns to its edges.
    static let inset = CGFloat(LayoutGrid.inset)
    /// The room between two columns at the spacing the sidebar is designed
    /// with.
    static let designedGap = CGFloat(LayoutGrid.designedGap)
    /// The least room between two columns, at any spacing, so their plates
    /// never touch.
    static let leastGap = CGFloat(LayoutGrid.leastGap)
    /// How tall a button's plate stands in its column.
    static let plateHeight = CGFloat(LayoutPieceKind.unitPoints)

    /// The columns of a sidebar of the standard width at the spacing it is
    /// designed with.
    fileprivate static let designed = BrowserLayoutGrid(
        width: CGFloat(LayoutEdge.standardSideWidth), gap: designedGap)

    // MARK: - Variables

    /// How many columns the width holds.
    let count: Int
    /// How wide each column draws.
    let column: CGFloat
    /// The room between two columns.
    let gap: CGFloat

    /// How far one column's start is from the next's.
    var pitch: CGFloat { column + gap }

    /// The columns as the core measures them.
    var facts: LayoutGridFacts { LayoutGridFacts(count: count, gap: Double(gap), pitch: Double(pitch)) }

    // MARK: - Initializers

    /// The columns a side `width` wide holds with `gap` between them.
    init(width: CGFloat, gap: CGFloat) {
        let grid = try? CrestCore.answer(MeasureColumns(width: Double(width), gap: Double(gap)))
        count = grid?.count ?? 1
        column = CGFloat(grid?.column ?? 0)
        self.gap = gap
    }

    /// The columns as the core stands a window on them.
    init(_ grid: LayoutGrid) {
        count = grid.count
        column = CGFloat(grid.column)
        gap = CGFloat(grid.gap)
    }

    /// Columns `column` wide with `gap` between them, as a piece standing in
    /// some of them measures them.
    init(column: CGFloat, gap: CGFloat) {
        count = LayoutGrid.standardCount
        self.column = max(0, column)
        self.gap = gap
    }

    /// The columns a piece `width` wide that takes `columns` of them stands
    /// in, at the person's spacing.
    @MainActor init(piece width: CGFloat, across columns: Int) {
        let gap = Self.spacedGap
        self.init(column: (width - CGFloat(columns - 1) * gap) / CGFloat(max(1, columns)), gap: gap)
    }

    /// The columns a side `width` wide holds at the person's spacing.
    @MainActor init(width: CGFloat) {
        self.init(width: width, gap: Self.spacedGap)
    }

    /// The columns a bar carries where there is no sidebar to carry them
    /// from: those of a sidebar of the standard width, at the person's
    /// spacing.
    @MainActor static var standard: BrowserLayoutGrid {
        BrowserLayoutGrid(width: CGFloat(LayoutEdge.standardSideWidth))
    }

    /// The room between two columns at the person's spacing.
    @MainActor static var spacedGap: CGFloat {
        BrowserDeviceAppearanceStore.shared.sidebarSpacing.gap(designedGap, minimum: leastGap)
    }

    // MARK: - Actions - Measuring

    /// How far `columns` columns reach, with the gaps between them.
    func span(_ columns: Int) -> CGFloat {
        guard columns > 0 else { return 0 }
        return CGFloat(columns) * column + CGFloat(columns - 1) * gap
    }

    /// How many columns a side `width` wide stands on, counting a rail as
    /// one, at the person's spacing.
    @MainActor static func count(ofSide width: CGFloat) -> Int {
        width <= CGFloat(LayoutEdge.railMaximumWidth) ? 1 : BrowserLayoutGrid(width: width).count
    }
}

/// The band a run of buttons stands in: how deep it is across the run, all of
/// which a button's press reaches over, and whether it is one of a bar's two
/// rows, which holds no buttons one over another.
struct BrowserLayoutBand: Equatable, Sendable {
    // MARK: - Static Variables

    /// Nowhere a press reaches past its button.
    static let none = BrowserLayoutBand(depth: 0)

    // MARK: - Variables

    let depth: CGFloat
    var sharesBar = false

    // MARK: - Actions - Making

    /// The band of a bar's row where the bar stands `rows` of them.
    static func row(of rows: Int) -> BrowserLayoutBand {
        rows > 1
            ? BrowserLayoutBand(depth: CGFloat(LayoutEdge.barRowPitch), sharesBar: true)
            : BrowserLayoutBand(depth: BrowserLayoutPlan.titleBarHeight)
    }
}

// MARK: - Environment

extension EnvironmentValues {
    /// The columns the rows here stand on: their side's, or the sidebar's
    /// carried across a bar.
    @Entry var browserLayoutGrid = BrowserLayoutGrid.designed
    /// How many of a wide side's columns the piece here takes, or nil where
    /// it takes the whole side.
    @Entry var browserLayoutColumns: Int?
    /// Whether the piece here takes both rows of a two-row bar.
    @Entry var browserLayoutSpansRows = false
    /// The band the run of the pieces here stands in.
    @Entry var browserLayoutBand = BrowserLayoutBand.none
}
