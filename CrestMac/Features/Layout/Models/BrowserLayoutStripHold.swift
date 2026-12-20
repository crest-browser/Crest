import CoreGraphics
import Foundation

/// A chip of the tab strip carried and held still over another for a moment:
/// the chip it is over opens its parts, as a tab's row does in the sidebar,
/// each making a split or a folder with it, or, a closed folder's, takes it
/// whole at its end. A favicon chip widens its parts to `zoneWidth`; a
/// split's outline offers its two ends.
struct BrowserLayoutStripHold: Equatable {
    // MARK: - Static Variables

    /// How long the pointer holds still before the parts open.
    static let delay: Duration = .milliseconds(300)
    /// How far the pointer may drift and still count as holding still.
    static let stillness: CGFloat = 4
    /// The least the parts reach across, wider than a favicon chip.
    static let zoneWidth: CGFloat = 120

    // MARK: - Variables

    /// The row the chip is held over: a tab's, a split's or a closed
    /// folder's.
    let rowID: UUID
    /// The parts the core offers there, in order; none over a closed folder.
    let parts: [BrowserSidebarTabDrop.Part]
    /// Where the parts lie along the strip.
    let zone: BrowserLayoutStripLift.Span
    /// The part the pointer is over.
    let lit: Int
    /// The row's identity as the sidebar's parts know it.
    let itemID: BrowserSidebarReorderItemID
    /// Where a closed folder takes the carried chip, which has no parts.
    private let inside: SidebarLandingPlace?

    /// Whether the chip held over opens parts, rather than taking the
    /// carried chip whole.
    var opensParts: Bool { !parts.isEmpty }

    /// The parts as the drop zones draw them.
    var highlight: BrowserSidebarTabDrop.Highlight {
        BrowserSidebarTabDrop.Highlight(rowID: itemID, parts: parts, lit: lit)
    }

    /// Where letting go lands the carried chip.
    var landing: SidebarLandingPlace { inside ?? parts[lit].landing }

    // MARK: - Initializers

    /// The parts of `drop` that `offers` allows, laid across `span` and as
    /// wide as `zoneWidth` at least, lit at `x`; nil where none is allowed.
    init?(
        _ drop: BrowserSidebarTabDrop, rowID: UUID, over span: BrowserLayoutStripLift.Span, at x: CGFloat,
        offers: (BrowserSidebarTabDrop.Part) -> Bool
    ) {
        let parts = drop.candidates.filter(offers)
        guard !parts.isEmpty else { return nil }
        let width = max(span.length, Self.zoneWidth)
        self.rowID = rowID
        self.parts = parts
        self.zone = BrowserLayoutStripLift.Span(start: span.centre - width / 2, length: width)
        self.itemID = drop.rowID
        self.lit = Self.part(at: x, in: zone, of: parts.count)
        self.inside = nil
    }

    /// A closed folder's chip lying across `span`, which takes the carried
    /// chip at `landing` where `offers` allows it; nil where it does not.
    init?(
        into folderID: UUID, at landing: SidebarLandingPlace, over span: BrowserLayoutStripLift.Span,
        offers: (SidebarLandingPlace) -> Bool
    ) {
        guard offers(landing) else { return nil }
        self.init(rowID: folderID, parts: [], zone: span, lit: 0, itemID: .folder(folderID), inside: landing)
    }

    private init(
        rowID: UUID, parts: [BrowserSidebarTabDrop.Part], zone: BrowserLayoutStripLift.Span, lit: Int,
        itemID: BrowserSidebarReorderItemID, inside: SidebarLandingPlace?
    ) {
        self.rowID = rowID
        self.parts = parts
        self.zone = zone
        self.lit = lit
        self.itemID = itemID
        self.inside = inside
    }

    // MARK: - Actions - Aiming

    /// Whether `x` lies over the parts.
    func contains(_ x: CGFloat) -> Bool {
        x >= zone.start && x <= zone.start + zone.length
    }

    /// The hold with the part under `x` lit.
    func aimed(at x: CGFloat) -> Self {
        guard opensParts else { return self }
        return Self(
            rowID: rowID, parts: parts, zone: zone, lit: Self.part(at: x, in: zone, of: parts.count), itemID: itemID,
            inside: inside)
    }

    private static func part(at x: CGFloat, in zone: BrowserLayoutStripLift.Span, of count: Int) -> Int {
        BrowserSidebarTabDrop.part(at: x, across: CGRect(x: zone.start, y: 0, width: zone.length, height: 1), of: count)
    }
}
