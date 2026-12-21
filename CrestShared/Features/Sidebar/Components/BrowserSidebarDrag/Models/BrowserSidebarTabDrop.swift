import CoreGraphics
import Foundation

/// What letting go over the middle of a saved or open tab's row makes, part
/// by part across the row: on its left a split with the carried tab first, in
/// its middle a folder of the two, on its right a split with the carried tab
/// last, made in the tab's own section. A split's tabs offer only their two
/// sides, since no folder goes in a split, and a split shown as one row, or a
/// split's chip across a bar, offers its two ends. Which parts stand, and
/// which is lit, is the core's to say, from the drop targets it listed as the
/// lift began.
enum BrowserSidebarTabDrop {
    // MARK: - Types

    /// One part of the row, and what letting go over it makes.
    struct Part: Hashable, Sendable {
        /// The tab the lift makes a split or a folder with.
        let tabID: UUID
        /// Whether the part makes a folder rather than a split.
        let makesFolder: Bool
        /// The member the lift becomes in the split, or nil after the others.
        let index: Int?
        /// How many tabs the split holds once the lift joins it.
        let slots: Int
        /// Where the lift stands among those tabs.
        let carriedSlot: Int

        /// What letting go over the part makes, as the part and the bubble
        /// under the carried tab name it.
        var title: LocalizedStringResource {
            makesFolder ? "New Folder" : slots > 2 ? "Add to Split" : "Split"
        }
    }

    /// The row's parts as the lift over it lights them.
    struct Highlight: Equatable, Sendable {
        let rowID: BrowserSidebarReorderItemID
        let parts: [Part]
        /// The part the pointer is over.
        let lit: Int

        /// What letting go where the pointer is makes.
        var litPart: Part {
            parts[lit]
        }
    }

    // MARK: - Static Variables

    /// The least the parts reach across a narrow chip, about its middle, so a
    /// pointer can pick between them.
    static let partsReach: CGFloat = 120
}

extension BrowserSidebarTabDrop.Part {
    // MARK: - Initializers

    /// The part the core offers as `part`.
    init(_ part: CarryTabPart) {
        self.init(
            tabID: part.tabID, makesFolder: part.makesFolder, index: part.index, slots: part.slots,
            carriedSlot: part.carriedSlot)
    }
}

extension BrowserSidebarTabDrop.Highlight {
    // MARK: - Initializers

    /// The parts across the row a carry aims at as `drop`, lit where the
    /// core says the pointer is.
    init(_ drop: CarryOnTab) {
        self.init(
            rowID: BrowserSidebarReorderItemID(drop.row), parts: drop.parts.map(BrowserSidebarTabDrop.Part.init),
            lit: drop.lit)
    }
}
