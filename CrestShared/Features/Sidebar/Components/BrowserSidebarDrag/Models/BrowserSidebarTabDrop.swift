import CoreGraphics
import Foundation

/// What letting go over the middle of a saved or open tab's row makes, part
/// by part across the row: on its left a split with the carried tab first, in
/// its middle a folder of the two, on its right a split with the carried tab
/// last, made in the tab's own section. A split's tabs offer only their two
/// sides, since no folder goes in a split, and a split shown as one row
/// offers its two ends. Which parts
/// stand is the core's to say, from the drop targets it listed as the lift
/// began.
struct BrowserSidebarTabDrop: Hashable, Sendable {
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

        /// Where the core lands a lift let go over this part.
        var landing: SidebarLandingPlace {
            makesFolder
                ? .sidebarTabCentre(SidebarTabCentre(tabID: tabID))
                : .sidebarTabSide(SidebarTabSide(tabID: tabID, index: index))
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

    // MARK: - Variables

    /// The row the parts lie across: a tab's, or a split's shown as one row.
    let rowID: BrowserSidebarReorderItemID
    /// The tab a split is made with or joined through.
    let tabID: UUID
    /// Where that tab stands in an opened split, or nil for a tab of its own
    /// or a split shown as one row.
    let memberIndex: Int?
    /// How many tabs the row holds.
    let memberCount: Int
    /// Whether a folder may be made around the tab: a saved or open tab of
    /// its own at the top level.
    let folds: Bool

    // MARK: - Initializers

    /// A tab's own row, which may make a folder at the top level.
    static func tab(_ tabID: UUID, folds: Bool) -> Self {
        Self(rowID: .tab(tabID), tabID: tabID, memberIndex: nil, memberCount: 1, folds: folds)
    }

    /// The row of the tab at `index` of an opened split of `count` tabs.
    static func member(_ tabID: UUID, at index: Int, of count: Int) -> Self {
        Self(rowID: .tab(tabID), tabID: tabID, memberIndex: index, memberCount: count, folds: false)
    }

    /// A split of `count` tabs shown as one row, joined through `firstTabID`.
    static func split(_ groupID: UUID, firstTabID: UUID, count: Int) -> Self {
        Self(rowID: .splitGroup(groupID), tabID: firstTabID, memberIndex: nil, memberCount: count, folds: false)
    }

    // MARK: - Actions - Parts

    /// Every part the row may offer, in order, before the core says which
    /// it allows.
    var candidates: [Part] {
        let before = memberIndex ?? 0
        let leading = Part(
            tabID: tabID, makesFolder: false, index: before, slots: memberCount + 1, carriedSlot: before)
        let trailing = Part(
            tabID: tabID, makesFolder: false, index: memberIndex.map { $0 + 1 }, slots: memberCount + 1,
            carriedSlot: memberIndex.map { $0 + 1 } ?? memberCount)
        let folder = Part(tabID: tabID, makesFolder: true, index: nil, slots: 0, carriedSlot: 0)
        return folds ? [leading, folder, trailing] : [leading, trailing]
    }

    /// The part `x` falls in across `frame`, of `count` parts.
    static func part(at x: CGFloat, across frame: CGRect, of count: Int) -> Int {
        guard count > 1, frame.width > 0 else { return 0 }
        let share = (x - frame.minX) / frame.width
        return min(count - 1, max(0, Int(share * CGFloat(count))))
    }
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
        self.init(rowID: BrowserSidebarReorderItemID(drop.row), parts: drop.parts.map(BrowserSidebarTabDrop.Part.init), lit: drop.lit)
    }
}
