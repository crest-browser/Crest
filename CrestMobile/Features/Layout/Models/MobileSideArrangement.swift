import SwiftUI

/// What the sidebar draws where the window has a layout of its own: the parts
/// of its side, and what the system's column holds beside it. Without one, the
/// sidebar draws itself as Crest first had it.
struct MobileSideArrangement {
    // MARK: - Types

    /// A line that pages with the Space. The one with the open tabs keeps its
    /// view, and so the place of its list, from one layout to the next, whose
    /// pieces are others.
    struct BodyLine: Identifiable {
        let id: UUID?
        let item: LayoutItem

        var holdsOpenTabs: Bool { item.pieces.contains { $0.kind == .openTabs } }

        init(_ item: LayoutItem) {
            self.item = item
            id = item.pieces.contains { $0.kind == .openTabs } ? nil : item.lineID
        }
    }

    // MARK: - Variables

    /// The parts of the side the sidebar draws, all of them empty where the
    /// layout has no such side.
    let parts: LayoutEdgeParts
    /// Whether the side draws as a rail of icons.
    let isRail: Bool
    /// The room the window's own buttons take at the start of its first line.
    let headInset: CGFloat
    /// The room they take over its first line, where they don't fit beside it.
    let topInset: CGFloat
    /// What the system's column holds, or nil for a window with none.
    let column: TouchColumnPlacement?
    /// What the pieces act on.
    let pieces: MobileLayoutPieceContext

    /// How much farther in than the rest its first line starts.
    var firstLineInset: CGFloat { max(0, headInset - MobileLayoutSideLines.inset) }

    /// The lines that page with the Space.
    var bodyLines: [BodyLine] { parts.body.map(BodyLine.init) }

    /// Whether one of its lines is the address field, whose place the
    /// Library's search takes while it is open.
    var holdsAddress: Bool { parts.head.contains { $0.isAddress } }

    /// Whether the open tabs stand down this side, rather than across a bar.
    var holdsOpenTabs: Bool { bodyLines.contains(where: \.holdsOpenTabs) }

    // MARK: - Initializers

    init(_ placement: TouchWindowPlacement, pieces: MobileLayoutPieceContext) {
        let side = placement.sidebar
        parts = side?.parts ?? LayoutEdgeParts(leading: [], head: [], body: [], foot: [], trailing: [])
        isRail = side?.isRail == true
        headInset = CGFloat(side?.headInset ?? 0)
        topInset = CGFloat(side?.topInset ?? 0)
        column = placement.column
        self.pieces = pieces
    }
}

extension EnvironmentValues {
    /// How the sidebar stands in a window with a layout of its own, or nil
    /// for the sidebar as Crest first had it.
    @Entry var mobileSideArrangement: MobileSideArrangement?
}
