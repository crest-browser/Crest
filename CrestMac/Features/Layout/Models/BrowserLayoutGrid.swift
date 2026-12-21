import SwiftUI

/// The columns a sidebar stands on: as many as its width holds at the width
/// a column is designed with, each stretched so they share the width
/// exactly, the person's spacing apart and a side's inset from its edges.
///
/// Every button across a side stands in a column of its own, the window's
/// buttons in two, and a bar carries its sidebar's columns across the page
/// as they are rather than stretching them to its own length.
struct BrowserLayoutGrid: Equatable, Sendable {
    // MARK: - Static Variables

    /// The room from a side's first and last columns to its edges.
    static let inset = CrestSpacing.small
    /// The room between two columns at the spacing the sidebar is designed
    /// with.
    static let designedGap = CrestSpacing.small
    /// The least room between two columns, at any spacing, so their plates
    /// never touch.
    static let leastGap: CGFloat = 2
    /// How many columns a sidebar of the standard width holds: the window's
    /// buttons, the sidebar toggle, back, forward and reload.
    static let standardCount = 6
    /// How wide a column is designed: the standard count of them, the
    /// designed gap apart, across a sidebar of the standard width.
    static let designedColumn =
        (CGFloat(LayoutEdge.standardSideWidth) - 2 * inset - CGFloat(standardCount - 1) * designedGap)
        / CGFloat(standardCount)
    /// How tall a button's plate stands in its column.
    static let plateHeight = CGFloat(LayoutPieceKind.unitPoints)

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
        let usable = max(0, width - 2 * Self.inset)
        count = max(1, Int(((usable + gap) / (Self.designedColumn + gap)).rounded()))
        column = max(0, (usable - CGFloat(count - 1) * gap) / CGFloat(count))
        self.gap = gap
    }

    /// Columns `column` wide with `gap` between them, as a piece standing in
    /// some of them measures them.
    init(column: CGFloat, gap: CGFloat) {
        count = Self.standardCount
        self.column = max(0, column)
        self.gap = gap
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

    /// The fewest columns of the designed width that reach `width`, as a
    /// piece whose least is given in points takes them.
    static func columns(reaching width: CGFloat, gap: CGFloat) -> Int {
        max(1, Int(((width + gap - 0.5) / (designedColumn + gap)).rounded(.up)))
    }

    /// The narrowest a side holding `columns` columns stands: where it
    /// would round down to one fewer.
    static func floor(columns: Int, gap: CGFloat) -> CGFloat {
        guard columns > 0 else { return 0 }
        return (2 * inset + (CGFloat(columns) - 0.5) * (designedColumn + gap) - gap).rounded(.up)
    }

    // MARK: - Actions - Settling

    /// How wide a side holding `columns` columns stands with `gap` between
    /// them.
    static func width(columns: Int, gap: CGFloat) -> CGFloat {
        (2 * inset + CGFloat(columns) * (designedColumn + gap) - gap).rounded(.up)
    }

    /// The widths a side settles at within `range`, a whole number of
    /// columns each at the person's spacing, as a bar settles at a whole
    /// number of rows: a rail one unit wide, as deep as a bar's single row,
    /// then a wide side at each count of columns from two.
    @MainActor static func sideWidths(in range: ClosedRange<CGFloat> = wideRange) -> [CGFloat] {
        let gap = spacedGap
        let wide = (2...).lazy
            .map { width(columns: $0, gap: gap) }
            .prefix(while: { $0 <= range.upperBound })
            .filter { $0 >= range.lowerBound }
        return [CGFloat(LayoutEdge.railMinimumWidth)] + Array(wide)
    }

    /// The narrowest and widest a wide side may be.
    static let wideRange = CGFloat(LayoutEdge.wideMinimumWidth)...CGFloat(LayoutEdge.wideMaximumWidth)

    /// The width a side settles at nearest `width`, a wide one within
    /// `range`, and none narrower than `floor`.
    @MainActor static func settled(
        _ width: CGFloat, in range: ClosedRange<CGFloat> = wideRange,
        from floor: CGFloat = CGFloat(LayoutEdge.railMinimumWidth)
    ) -> CGFloat {
        sideWidths(in: range).filter { $0 >= floor }.min { abs($0 - width) < abs($1 - width) } ?? width
    }

    /// The widest a side settles at that a side `width` wide has room for,
    /// as a dragged edge brings each column in once it has, a wide one
    /// within `range`, and none narrower than `floor`.
    @MainActor static func fitting(
        _ width: CGFloat, in range: ClosedRange<CGFloat> = wideRange,
        from floor: CGFloat = CGFloat(LayoutEdge.railMinimumWidth)
    ) -> CGFloat {
        let widths = sideWidths(in: range).filter { $0 >= floor }
        return widths.last { $0 <= width + 0.5 } ?? widths.first ?? width
    }

    /// The narrowest a wide side within `range` settles at.
    @MainActor static func narrowestWide(in range: ClosedRange<CGFloat> = wideRange) -> CGFloat {
        sideWidths(in: range).first { $0 > CGFloat(LayoutEdge.railMaximumWidth) } ?? range.lowerBound
    }

    /// How many columns a side `width` wide stands on, counting a rail as
    /// one, at the person's spacing.
    @MainActor static func count(ofSide width: CGFloat) -> Int {
        width <= CGFloat(LayoutEdge.railMaximumWidth) ? 1 : BrowserLayoutGrid(width: width).count
    }
}

// MARK: - Environment

extension EnvironmentValues {
    /// The columns the rows here stand on: their side's, or the sidebar's
    /// carried across a bar.
    @Entry var browserLayoutGrid = BrowserLayoutGrid(
        width: CGFloat(LayoutEdge.standardSideWidth), gap: BrowserLayoutGrid.designedGap)
    /// Whether the piece here takes both rows of a two-row bar.
    @Entry var browserLayoutSpansRows = false
}
