import CoreGraphics
import Foundation
import Observation

/// What the core last answered for a lift, as the views around it draw it:
/// where it would land, what lights up there, and how the rows make room.
/// Each part is observed on its own and set only where it changed, so a view
/// redraws only for what it reads moving.
@Observable
@MainActor
final class BrowserSidebarCarryPicture {
    // MARK: - Types

    /// The room beside one row, so moving it from row to row redraws only the
    /// one or two whose spacing changed.
    @Observable
    @MainActor
    final class RowGapSlot {
        fileprivate(set) var topSpace: CGFloat = 0
        fileprivate(set) var bottomSpace: CGFloat = 0

        /// Opens `space` on the side of the row the room stands on.
        fileprivate func show(_ space: (top: CGFloat, bottom: CGFloat)) {
            if topSpace != space.top { topSpace = space.top }
            if bottomSpace != space.bottom { bottomSpace = space.bottom }
        }
    }

    /// The room in one section, so a lift inside it redraws only what draws
    /// that section's room instead of every folder in the Space.
    @Observable
    @MainActor
    final class SectionGapSlot {
        fileprivate(set) var anchor: BrowserSidebarReorderGapAnchor?
        fileprivate(set) var gapHeight: CGFloat = 0

        /// Opens the room `gapHeight` tall at `anchor`, or closes it for nil.
        fileprivate func show(_ anchor: BrowserSidebarReorderGapAnchor?, gapHeight: CGFloat) {
            if self.anchor != anchor { self.anchor = anchor }
            if self.gapHeight != gapHeight { self.gapHeight = gapHeight }
        }
    }

    private struct SectionGapKey: Hashable {
        let spaceID: UUID
        let section: BrowserSidebarReorderSection
    }

    // MARK: - Variables

    /// The carry as the core last aimed it, which goes back with the next
    /// step. Views read the parts of it below.
    @ObservationIgnored private(set) var carry: CarryState?
    /// Where the lift would land if it dropped now.
    private(set) var resolvedTarget: CarryTarget?
    /// Non-nil only while a drag hovers the page area for Split View insertion,
    /// keeping `BrowserRootPageSurface` completely idle during sidebar drags.
    private(set) var splitInsertionTarget: CarryTarget?
    /// Folder currently targeted for dropping inside, or nil when reordering
    /// between rows, so folder surfaces stay idle during row reordering.
    private var targetedFolderID: UUID?
    /// The parts across the open tab's row the lift would make a split or a
    /// folder with, lit where it is, or nil when reordering between rows, so
    /// tab rows stay idle during reordering.
    private(set) var tabDropHighlight: BrowserSidebarTabDrop.Highlight?
    /// The parts a row too short across for them floats out of it, lit
    /// where the lift is, which the window's top layer draws; nil while the
    /// lift aims at no such row.
    private(set) var floatingTabDrop: BrowserSidebarTabDrop.Highlight?
    /// What the person is told of the target the lift is over when the core
    /// refuses it there, whatever the lift carries; releasing there commits
    /// nothing.
    private(set) var constraintMessage: String?
    /// Whether the lift has been over the page, which latches its host for the
    /// drag so its web view does not change parents repeatedly.
    private(set) var hasEnteredSplitContent = false
    /// The shape the lift takes over what it aims at, or nil for a lift that
    /// keeps its own art. It changes only as the preview morphs (row <->
    /// pinned tile <-> split card) rather than on every row crossed.
    private(set) var previewShape: BrowserTabDragPreviewShape?
    /// How the rows make room for the lift, as the core lays it out, or nil
    /// while it lays out none.
    @ObservationIgnored private(set) var layout: CarryLayout?
    /// Flips only when a reorder layout starts or ends, letting virtual runs
    /// avoid observing every gap movement across unrelated sections.
    private(set) var isLayoutActive = false
    /// Stable height of the lifted item/batch while a layout is active, so
    /// non-virtual containers never observe `layout` just for lifted height.
    private(set) var activeLiftHeight: CGFloat = 0
    /// How far each row steps aside: in the sidebar's list aimed into while
    /// the core lays out no room, and in a strip of the layout whenever the
    /// core moves its rows.
    private var shifts: [BrowserSidebarReorderItemID: CarryRowShift] = [:]
    /// How far each mark drawn among a strip's rows stands from where it was
    /// drawn, by its key.
    private var markShifts: [UUID: CGSize] = [:]
    /// Where the insertion line stands in the list aimed into, while the core
    /// lays out no room.
    private var marker: BrowserSidebarReorderGapAnchor?
    /// The room the list aimed into reserves for a row arriving from another,
    /// while the core lays out no room.
    private var reservation: CGFloat = 0
    /// The tiles each Space's pinned tabs leave out and the slot they open,
    /// by Space.
    private(set) var pinSlots: [UUID: CarryPinSlots] = [:]
    /// The room each section and row that asked shows while the core lays
    /// room out, and none otherwise: a view asks again as room next opens, so
    /// no slot outlives the rows it was made for.
    @ObservationIgnored private var sectionGapSlots: [SectionGapKey: SectionGapSlot] = [:]
    @ObservationIgnored private var rowGapSlots: [BrowserSidebarReorderItemID: RowGapSlot] = [:]
    @ObservationIgnored private var activeGapKey: SectionGapKey?
    @ObservationIgnored private var activeRowGapID: BrowserSidebarReorderItemID?

    /// How tall the room the core opens stands.
    private var gapHeight: CGFloat { CGFloat(layout?.gapLength ?? 0) }

    // MARK: - Actions - Showing

    /// Shows what the core answered for the carry, each part set only where
    /// it changed, or nothing for nil.
    func show(_ next: CarryState?) {
        carry = next
        let target = next?.target
        if resolvedTarget != target { resolvedTarget = target }
        let split = next?.splitInsertion == nil ? nil : target
        if splitInsertionTarget != split { splitInsertionTarget = split }
        if targetedFolderID != next?.targetedFolderID { targetedFolderID = next?.targetedFolderID }
        let tabDrop = next?.tabDrop.map(BrowserSidebarTabDrop.Highlight.init)
        let onRow = tabDrop?.floating == nil ? tabDrop : nil
        if tabDropHighlight != onRow { tabDropHighlight = onRow }
        let floating = tabDrop?.floating == nil ? nil : tabDrop
        if floatingTabDrop != floating { floatingTabDrop = floating }
        let message = next?.refusal?.placementExplanation
        if constraintMessage != message { constraintMessage = message }
        let enteredPage = next?.enteredPage ?? false
        if hasEnteredSplitContent != enteredPage { hasEnteredSplitContent = enteredPage }
        let shape = next?.shape.flatMap(BrowserTabDragPreviewShape.carried)
        if previewShape != shape { previewShape = shape }
        if layout != next?.layout {
            layout = next?.layout
            showRoom()
        }
        let shifts = Dictionary(
            (next?.shifts ?? []).map { (BrowserSidebarReorderItemID($0.row), $0) },
            uniquingKeysWith: { first, _ in first })
        if self.shifts != shifts { self.shifts = shifts }
        let markShifts = Dictionary(
            (next?.markShifts ?? []).map { ($0.mark, CGSize(width: $0.x, height: $0.y)) },
            uniquingKeysWith: { first, _ in first })
        if self.markShifts != markShifts { self.markShifts = markShifts }
        let marker = next?.marker?.gapAnchor
        if self.marker != marker { self.marker = marker }
        let reservation = CGFloat(next?.reservation ?? 0)
        if self.reservation != reservation { self.reservation = reservation }
        let pinSlots = Dictionary((next?.pins ?? []).map { ($0.spaceID, $0) }, uniquingKeysWith: { first, _ in first })
        if self.pinSlots != pinSlots { self.pinSlots = pinSlots }
    }

    /// Opens the room the layout makes, closing it where it stood before, and
    /// lets every slot go once there is no layout.
    private func showRoom() {
        let isActive = layout != nil
        if isLayoutActive != isActive { isLayoutActive = isActive }
        let liftHeight = CGFloat(layout?.sourceFrame.height ?? 0)
        if activeLiftHeight != liftHeight { activeLiftHeight = liftHeight }
        // A strip of the layout opens its own room, by the rows it steps aside.
        let gap = layout?.gap.flatMap { $0.holder == nil ? $0 : nil }
        let anchor = gap?.anchor.gapAnchor
        let gapKey = gap.map { SectionGapKey(spaceID: $0.spaceID, section: $0.section.reorderSection) }
        if let previous = activeGapKey, previous != gapKey {
            sectionGapSlots[previous]?.show(nil, gapHeight: 0)
        }
        activeGapKey = gapKey
        if let gapKey { sectionGapSlots[gapKey]?.show(anchor, gapHeight: gapHeight) }
        let rowID = anchor?.rowID
        if let previous = activeRowGapID, previous != rowID {
            rowGapSlots[previous]?.show((0, 0))
        }
        activeRowGapID = rowID
        if let rowID { rowGapSlots[rowID]?.show(gapSpace(beside: rowID)) }
        if !isActive {
            sectionGapSlots = [:]
            rowGapSlots = [:]
        }
    }

    // MARK: - Actions - Room

    /// The room beside the row `itemID`, asked for while a layout is active.
    func rowGapSlot(for itemID: BrowserSidebarReorderItemID) -> RowGapSlot {
        if let existing = rowGapSlots[itemID] { return existing }
        let slot = RowGapSlot()
        slot.show(gapSpace(beside: itemID))
        rowGapSlots[itemID] = slot
        return slot
    }

    /// The room in `section` of `space`, asked for while a layout is active.
    func sectionGapSlot(
        for section: BrowserSidebarReorderSection, in space: BrowserSpaceRuntimeAssignment
    ) -> SectionGapSlot {
        let key = SectionGapKey(spaceID: space.spaceID, section: section)
        if let existing = sectionGapSlots[key] { return existing }
        let slot = SectionGapSlot()
        if activeGapKey == key, layout?.gap?.holder == nil {
            slot.show(layout?.gap?.anchor.gapAnchor, gapHeight: gapHeight)
        }
        sectionGapSlots[key] = slot
        return slot
    }

    /// The room the open gap makes above and below the row `id`, in the
    /// sidebar.
    private func gapSpace(beside id: BrowserSidebarReorderItemID) -> (top: CGFloat, bottom: CGFloat) {
        guard layout?.gap?.holder == nil else { return (0, 0) }
        return switch layout?.gap?.anchor.gapAnchor.side(of: id) {
        case .before?: (gapHeight, 0)
        case .after?: (0, gapHeight)
        case nil: (0, 0)
        }
    }

    // MARK: - Actions - Stepping aside

    /// How far the row `id` of `space` steps aside for the lift, while the
    /// core lays out no room for it.
    func displacement(for id: BrowserSidebarReorderItemID, in space: BrowserSpaceRuntimeAssignment) -> CGSize {
        guard sidebarInsertion(in: space) != nil, let shift = shifts[id] else { return .zero }
        return CGSize(width: shift.x, height: shift.y)
    }

    /// How far the row `id` of a strip of the layout stands from where it
    /// was drawn, and how much longer it grows along the strip, as the core
    /// moves the strip's rows for the lift; nil for one it leaves in place.
    func step(of id: BrowserSidebarReorderItemID) -> CarryRowShift? {
        guard isLayoutActive else { return nil }
        return shifts[id]
    }

    /// How far the mark `key` among a strip's rows stands from where it was
    /// drawn.
    func markShift(of key: UUID) -> CGSize {
        markShifts[key] ?? .zero
    }

    func incomingLiftReservationHeight(
        for section: BrowserSidebarReorderSection, in space: BrowserSpaceRuntimeAssignment
    ) -> CGFloat {
        guard !isLayoutActive, let insertion = sidebarInsertion(in: space), insertion.section == section.carrySection
        else { return 0 }
        return reservation
    }

    // MARK: - Actions - Marking the target

    /// The insertion line beside the row `id`, or nil where it stands beside
    /// another.
    func indicator(
        for id: BrowserSidebarReorderItemID, in space: BrowserSpaceRuntimeAssignment
    ) -> BrowserSidebarReorderIndicator? {
        guard let insertion = sidebarInsertion(in: space), let side = marker?.side(of: id) else { return nil }
        return BrowserSidebarReorderIndicator(side: side, flowsHorizontally: insertion.arrangement.runsAcross)
    }

    func emptySectionIndicator(
        for section: BrowserSidebarReorderSection, in space: BrowserSpaceRuntimeAssignment
    ) -> BrowserSidebarReorderIndicator? {
        guard let insertion = sidebarInsertion(in: space), insertion.section == section.carrySection,
            marker == .emptySection
        else { return nil }
        return BrowserSidebarReorderIndicator(side: .before, flowsHorizontally: section.flowsHorizontally)
    }

    func isTargetedFolder(_ folderID: UUID) -> Bool {
        targetedFolderID == folderID
    }

    /// Whether the lift is aimed into `space`'s pinned tiles, where it
    /// would be taken.
    func aimsIntoPins(of space: BrowserSpaceRuntimeAssignment) -> Bool {
        guard let insertion = resolvedTarget?.insertion else { return false }
        return insertion.spaceID == space.spaceID && !insertion.arrangement.givesWay && constraintMessage == nil
    }

    /// The landing among the rows of a list of `space`'s sidebar the lift
    /// aims at, or nil while it aims elsewhere.
    private func sidebarInsertion(in space: BrowserSpaceRuntimeAssignment) -> CarryInsert? {
        guard let insertion = resolvedTarget?.insertion, insertion.spaceID == space.spaceID, insertion.holder == nil
        else { return nil }
        return insertion
    }
}
