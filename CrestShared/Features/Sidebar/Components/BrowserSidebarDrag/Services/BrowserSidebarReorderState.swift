import CoreGraphics
import Foundation
import Observation

/// Coordinates lift lifecycle, landing, and what the core's aim shows for one
/// sidebar surface: a window's sidebar, or the Space manager, which lays out
/// every Space's sidebar page beside the others as a column. The sidebar
/// measures its rows and zones; the core aims each lift from what they
/// measured, at the column the pointer is over, so a lift reorders within
/// its own Space's page and carries across to another's the same way.
@Observable
@MainActor
final class BrowserSidebarReorderState {
    // MARK: - Types

    struct Lift: Equatable, Sendable {
        let item: BrowserSidebarReorderItem
        let section: BrowserSidebarReorderSection
        let rowSize: CGSize
        let grabOffset: CGSize
        var previewRows: [BrowserSidebarReorderRow] = []
        /// What the lift carries and where the core would let it land, asked
        /// once as it began; nil for a lift the core could not plan, which
        /// aims nowhere and drops nothing.
        var plan: BrowserSidebarLiftPlan? = nil
        /// The rows the lift carries, worked out once as it began, since
        /// every row asks whether it is one of them each time it renders.
        var rowIDs: Set<BrowserSidebarReorderItemID> = []
        /// The lift as the core carries it, or nil for a lift with no plan.
        var carried: CarryLift? = nil
    }

    // MARK: - Static Variables

    /// How long a row ignores its own activation after being dropped.
    static let activationSuppression: Duration = .milliseconds(100)

    /// Backstop for a provider query that never starts or completes a native drag.
    static let stagedLiftExpiration = BrowserTabDragState.sessionExpiration

    /// Backstop for a landing whose animation or display callback is lost.
    private static let landingExpiration: Duration = .seconds(1)
    /// How long the pointer holds still before the carry counts it as
    /// resting, which opens the parts of a tab that wait for it: a bar
    /// chip's, and those floated out of any row too short for them.
    private static let restDelay: Duration = .milliseconds(500)
    /// How far the pointer may drift and still count as holding still.
    private static let restStillness: CGFloat = 4

    /// The measures the sidebar draws its rows by, which the core aims with.
    private static let metrics = CarryMetrics(
        rowHeight: CrestLayout.sidebarRowHeight, folderIndent: BrowserFolderLayout.contentIndent,
        previewRowHeight: BrowserTabDragPreviewLayout.rowSize.height, partsReach: BrowserSidebarTabDrop.partsReach,
        partLength: BrowserSidebarTabDrop.partLength, floatingPartSize: BrowserSidebarTabDrop.floatingPartSize,
        floatingGap: CrestSpacing.small)

    /// Per-row gap state for non-virtual containers (folders, splits) so
    /// moving a drag gap between rows invalidates only the 1–2 rows whose
    /// spacing actually changed rather than all 14 folders.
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

    /// Per-section gap state so dragging inside one section invalidates only
    /// what draws that section's gap instead of every folder in the Space.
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

    private(set) var lift: Lift?
    /// Updated at 120 Hz during a drag without invalidating SwiftUI views; the
    /// floating preview window and edge autoscroll observe pointer moves
    /// directly via `addPointerObserver`.
    @ObservationIgnored private(set) var pointer: CGPoint = .zero
    @ObservationIgnored private var pointerObservers: [UUID: @MainActor (CGPoint) -> Void] = [:]
    /// The carry as the core last aimed it, which goes back with the next
    /// step. Views read the parts of it below, each set only as it changes.
    @ObservationIgnored private var carry: CarryState?
    /// Where the pointer began holding still, whether it has rested there,
    /// and the wait until it does.
    @ObservationIgnored private var restAnchor: CGPoint?
    @ObservationIgnored private var rests = false
    @ObservationIgnored private var restTask: Task<Void, Never>?
    /// Where the lift would land if it dropped now.
    private(set) var resolvedTarget: CarryTarget?
    /// Non-nil only while a drag hovers the page area for Split View insertion,
    /// keeping `BrowserRootPageSurface` completely idle during sidebar drags.
    private(set) var splitInsertionTarget: CarryTarget?
    /// Folder currently targeted for dropping inside, or nil when reordering
    /// between rows, so folder surfaces stay idle during row reordering.
    private(set) var targetedFolderID: UUID?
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
    /// How the rows make room for the lift, as the core lays it out, or nil
    /// while it lays out none.
    @ObservationIgnored private var layout: CarryLayout?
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
    private var pinSlots: [UUID: CarryPinSlots] = [:]
    @ObservationIgnored private var sectionGapSlots: [SectionGapKey: SectionGapSlot] = [:]
    @ObservationIgnored private var activeGapKey: SectionGapKey?
    @ObservationIgnored private var rowGapSlots: [BrowserSidebarReorderItemID: RowGapSlot] = [:]
    @ObservationIgnored private var activeRowGapID: BrowserSidebarReorderItemID?
    /// Current preview shape, updated only when the preview actually morphs
    /// (row <-> pinned tile <-> split card) rather than on every row crossed.
    private(set) var previewShape: BrowserTabDragPreviewShape?
    private(set) var landingPreview: BrowserSidebarFloatingLift?
    @ObservationIgnored weak var landingPresenter: (any BrowserSidebarLandingPresenter)?
    @ObservationIgnored private var landingExpirationTask: Task<Void, Never>?
    @ObservationIgnored private var landingDestination: BrowserSidebarDropReceipt?
    @ObservationIgnored private var landingRowHeights: [BrowserSidebarReorderItemID: CGFloat] = [:]

    func landingRevealID(for item: BrowserSidebarReorderItem) -> UUID? {
        guard let landing = landingPreview?.landing,
            receivesLanding(item)
        else { return nil }
        return landing.id
    }

    func landingHeight(for item: BrowserSidebarReorderItem) -> CGFloat? {
        guard landingPreview != nil, receivesLanding(item) else { return nil }
        return landingRowHeights[item.id]
    }

    func holdsLandingHeight(for folder: BrowserFolderRuntimeAssignment) -> Bool {
        landingPreview != nil && landingDestination?.assignment.spaceID == folder.spaceID
            && landingDestination?.assignment.profileID == folder.profileID
            && landingRowHeights[.folder(folder.folderID)] != nil
    }

    func revealLanding(_ id: UUID) {
        guard landingPreview?.landing?.id == id else { return }
        landingPreview?.landing?.isRevealing = true
    }

    func landingRowIsReady(_ id: UUID) {
        guard landingPreview?.landing?.id == id else { return }
        landingPresenter?.landingRowIsReady(id)
    }

    func hidesSource(_ item: BrowserSidebarReorderItem) -> Bool {
        hidesRow(item.id, in: item.spaceAssignment)
    }

    /// Whether the row `id` of `space` is out of sight: carried, or waiting
    /// for the lift landing on it.
    func hidesRow(_ id: BrowserSidebarReorderItemID, in space: BrowserSpaceRuntimeAssignment) -> Bool {
        isLifted(id) || (landingPreview?.landing?.isRevealing == false && receivesLanding(id, in: space))
    }

    private func receivesLanding(_ item: BrowserSidebarReorderItem) -> Bool {
        receivesLanding(item.id, in: item.spaceAssignment)
    }

    private func receivesLanding(_ id: BrowserSidebarReorderItemID, in space: BrowserSpaceRuntimeAssignment) -> Bool {
        landingPreview?.landing?.joinsSurface == false && landingDestination?.assignment == space
            && landingDestination?.rows.contains(id) == true
    }

    func finishLanding(_ id: UUID) {
        guard landingPreview?.landing?.id == id else { return }
        landingExpirationTask?.cancel()
        landingExpirationTask = nil
        landingPreview = nil
        landingDestination = nil
        landingRowHeights = [:]
        landingPresenter?.removeLanding(id)
    }

    /// The Space the lift is aimed at: the one whose column the pointer was
    /// last over, or the lift's own.
    private var targetSpace: BrowserSpaceRuntimeAssignment? {
        carry?.aimedSpaceID.flatMap(geometry.space) ?? lift?.item.spaceAssignment
    }

    private let geometry = BrowserSidebarReorderGeometry()

    // Staging holds the pager still before native input confirms a moving lift.
    private var stagedLift:
        (item: BrowserSidebarReorderItem, section: BrowserSidebarReorderSection, plan: BrowserSidebarLiftPlan?)?
    @ObservationIgnored private var stagedLiftExpirationTask: Task<Void, Never>?
    @ObservationIgnored private let stagedLiftExpiration: Duration
    /// The clock the drag's recovery deadlines wait on.
    @ObservationIgnored private let clock: any Clock<Duration>

    init(
        stagedLiftExpiration: Duration = BrowserSidebarReorderState.stagedLiftExpiration,
        clock: any Clock<Duration> = ContinuousClock()
    ) {
        self.stagedLiftExpiration = stagedLiftExpiration
        self.clock = clock
    }
    private(set) var isSuppressingActivation = false
    // Latch the content host for the drag so its WebView does not change parents repeatedly.
    private(set) var hasEnteredSplitContent = false
    var suppressesActivation: Bool {
        isDragging || isSuppressingActivation
    }
    @ObservationIgnored private var activationSuppressionTask: Task<Void, Never>?

    var isDragging: Bool { lift != nil }
    var hasLiftInFlight: Bool { lift != nil || stagedLift != nil }

    @ObservationIgnored private var sessionGeneration: UInt64 = 0

    var sessionToken: BrowserDragSessionToken? {
        hasLiftInFlight ? BrowserDragSessionToken(generation: sessionGeneration) : nil
    }

    @ObservationIgnored private var pointerContinuation:
        (
            session: BrowserDragSessionToken, update: (CGPoint, Bool) -> Void
        )?
    @ObservationIgnored private var lastPointerEvent: (timestamp: TimeInterval, released: Bool)?

    func retainPointerContinuation(
        session: BrowserDragSessionToken, update: @escaping (CGPoint, Bool) -> Void
    ) {
        guard sessionToken == session else { return }
        pointerContinuation = (session, update)
        lastPointerEvent = nil
    }

    func forwardPointerContinuation(at point: CGPoint, released: Bool, eventTimestamp: TimeInterval) {
        guard let continuation = pointerContinuation, continuation.session == sessionToken else { return }
        // Retained Space panes can each observe the same native window event.
        guard lastPointerEvent?.timestamp != eventTimestamp || lastPointerEvent?.released != released else { return }
        lastPointerEvent = (eventTimestamp, released)
        if released { pointerContinuation = nil }
        continuation.update(point, released)
    }

    func addPointerObserver(_ observer: @escaping @MainActor (CGPoint) -> Void) -> UUID {
        let id = UUID()
        pointerObservers[id] = observer
        return id
    }

    func removePointerObserver(_ id: UUID) {
        pointerObservers[id] = nil
    }

    private func notifyPointerObservers() {
        let current = pointer
        for observer in pointerObservers.values {
            observer(current)
        }
    }

    func rowGapSlot(for itemID: BrowserSidebarReorderItemID) -> RowGapSlot {
        if let existing = rowGapSlots[itemID] {
            return existing
        }
        let slot = RowGapSlot()
        if isLayoutActive { slot.show(gapSpace(beside: itemID)) }
        rowGapSlots[itemID] = slot
        return slot
    }

    func sectionGapSlot(
        for section: BrowserSidebarReorderSection,
        in space: BrowserSpaceRuntimeAssignment
    ) -> SectionGapSlot {
        let key = SectionGapKey(spaceID: space.spaceID, section: section)
        if let existing = sectionGapSlots[key] {
            return existing
        }
        let slot = SectionGapSlot()
        if activeGapKey == key, layout?.gap?.holder == nil {
            slot.show(layout?.gap?.anchor.gapAnchor, gapHeight: gapHeight)
        }
        sectionGapSlots[key] = slot
        return slot
    }

    /// How tall the room the core opens stands.
    private var gapHeight: CGFloat {
        CGFloat(layout?.gapLength ?? 0)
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

    /// Shows what the core answered for the carry, each part set only where
    /// it changed, so a view redraws only for what it reads moving.
    private func show(_ next: CarryState?) {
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
            syncLayoutSlots()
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

    private func syncLayoutSlots() {
        let isActive = layout != nil
        if isLayoutActive != isActive {
            isLayoutActive = isActive
        }
        let nextLiftHeight = CGFloat(layout?.sourceFrame.height ?? 0)
        if activeLiftHeight != nextLiftHeight {
            activeLiftHeight = nextLiftHeight
        }
        // A strip of the layout opens its own room, by the rows it steps aside.
        let gap = layout?.gap.flatMap { $0.holder == nil ? $0 : nil }
        let anchor = gap?.anchor.gapAnchor
        let nextKey = gap.map { SectionGapKey(spaceID: $0.spaceID, section: $0.section.reorderSection) }
        if let previousKey = activeGapKey, previousKey != nextKey {
            sectionGapSlots[previousKey]?.show(nil, gapHeight: 0)
        }
        activeGapKey = nextKey
        if let nextKey { sectionGapSlots[nextKey]?.show(anchor, gapHeight: gapHeight) }
        if !isActive {
            for slot in sectionGapSlots.values { slot.show(nil, gapHeight: 0) }
        }

        let nextRowGapID = anchor?.rowID
        if let previousID = activeRowGapID, previousID != nextRowGapID {
            rowGapSlots[previousID]?.show((0, 0))
        }
        activeRowGapID = nextRowGapID
        if let nextRowGapID { rowGapSlots[nextRowGapID]?.show(gapSpace(beside: nextRowGapID)) }
        if !isActive {
            for slot in rowGapSlots.values { slot.show((0, 0)) }
        }
    }

    func isLifted(_ id: BrowserSidebarReorderItemID) -> Bool {
        lift?.rowIDs.contains(id) == true
    }

    // MARK: - Geometry registration

    @discardableResult
    func register(
        row: BrowserSidebarReorderRow,
        owner: UUID,
        scrollRegionID: UUID? = nil,
        isContentRelative: Bool = false
    ) -> BrowserSidebarReorderRow {
        let globalRow = geometry.globalRow(
            row, scrollRegionID: scrollRegionID, isContentRelative: isContentRelative)
        // Freeze transformed rows during a lift; accept newly revealed lazy rows.
        // What a frozen row measures is kept for when the lift ends.
        guard !isDragging || geometry.row(row.id, in: row.space) == nil else {
            geometry.hold(
                row: row, owner: owner, scrollRegionID: scrollRegionID,
                isContentRelative: isContentRelative)
            return globalRow
        }
        geometry.register(
            row: row, owner: owner, scrollRegionID: scrollRegionID,
            isContentRelative: isContentRelative)
        return globalRow
    }

    func removeRow(_ id: BrowserSidebarReorderItemID, owner: UUID) {
        geometry.removeRow(id, owner: owner)
    }

    /// Registers `mark`, a line drawn among a strip's rows that scroll in
    /// the region `scrollRegionID` names, which holds still while a lift
    /// moves the rows around it.
    func register(mark: CarryMark, scrollRegionID: UUID?) {
        guard !isDragging || !geometry.holdsMark(mark.key) else {
            geometry.hold(mark: mark, scrollRegionID: scrollRegionID)
            return
        }
        geometry.register(mark: mark, scrollRegionID: scrollRegionID)
    }

    func removeMark(_ key: UUID) {
        geometry.removeMark(key)
    }

    /// Registers the edge of the window the holder `id` stands along, nil
    /// for the window's sidebar, from which the parts of its rows too short
    /// for them float in.
    func register(holder id: UUID?, edge: LayoutEdge) {
        geometry.register(holder: id, edge: edge)
    }

    func removeHolder(_ id: UUID) {
        geometry.removeHolder(id)
    }

    /// Registers where the window shows what a lift floats over, which the
    /// parts floated out of a row stay within.
    func register(bounds: CGRect) {
        geometry.register(bounds: bounds)
    }

    func register(virtualRun run: BrowserSidebarReorderGeometry.VirtualRowRun) {
        guard !isDragging || !geometry.hasVirtualRun(for: run.id, in: run.space) else {
            geometry.hold(virtualRun: run)
            return
        }
        geometry.register(virtualRun: run)
    }

    func removeVirtualRun(for id: UUID, in space: BrowserSpaceRuntimeAssignment) {
        geometry.removeVirtualRun(for: id, in: space)
    }

    private func registeredRows(in space: BrowserSpaceRuntimeAssignment) -> [BrowserSidebarReorderRow] {
        geometry.registeredRows(in: space)
    }

    func selectionRows(in space: BrowserSpaceRuntimeAssignment) -> [BrowserSidebarReorderRow] {
        geometry.selectionRows(in: space)
    }

    func register(
        zone: BrowserSidebarReorderZone,
        for id: UUID,
        sidebarViewportID: UUID? = nil,
        scrollRegionID: UUID? = nil,
        isContentRelative: Bool = false
    ) {
        // A zone holds still while a lift moves the rows around it, except
        // one that opens for the tab carried, which takes the place as it
        // grows: a line of pins, or the pinned section of a Space with none.
        let grows = zone.pinnedArrangement.opensPlace || zone.opensForLift
        guard !isDragging || grows || geometry.zones[id] == nil else {
            geometry.hold(
                zone: zone, for: id, sidebarViewportID: sidebarViewportID, scrollRegionID: scrollRegionID,
                isContentRelative: isContentRelative)
            return
        }
        geometry.register(
            zone: zone, for: id, sidebarViewportID: sidebarViewportID, scrollRegionID: scrollRegionID,
            isContentRelative: isContentRelative)
    }

    func register(scrollContentOrigin origin: CGPoint, for id: UUID) {
        geometry.register(scrollContentOrigin: origin, for: id)
    }

    func register(scrollContentOriginProvider provider: (@MainActor () -> CGPoint?)?, for id: UUID) {
        geometry.register(scrollContentOriginProvider: provider, for: id)
    }

    /// Where the scroll viewport `id` names shows its rows, the part of them
    /// a click can reach.
    func scrollRegionFrame(for id: UUID) -> CGRect? { geometry.scrollRegions[id] }

    /// Where the row of `item` in `space` is now, in the sidebar's global
    /// space, while it scrolls in the region `scrollRegionID` names, or stands
    /// above the list as a pinned tile for nil; nil while no row of it is laid
    /// out there.
    func registeredFrame(
        of item: BrowserSidebarReorderItemID, in space: BrowserSpaceRuntimeAssignment, scrollRegionID: UUID?
    ) -> CGRect? {
        guard let registered = geometry.row(item, in: space), registered.scrollRegionID == scrollRegionID else {
            return nil
        }
        return registered.row.frame
    }

    func register(
        selectionTarget itemID: BrowserSelectionItemID,
        in space: BrowserSpaceRuntimeAssignment,
        frame: CGRect,
        for id: UUID,
        sidebarViewportID: UUID? = nil,
        scrollRegionID: UUID? = nil,
        isContentRelative: Bool = false
    ) {
        geometry.register(
            selectionTarget: itemID,
            in: space,
            frame: frame,
            for: id,
            sidebarViewportID: sidebarViewportID,
            scrollRegionID: scrollRegionID,
            isContentRelative: isContentRelative
        )
    }

    func removeSelectionTarget(for id: UUID) {
        geometry.removeSelectionTarget(for: id)
    }

    func updateSelectionControl(_ control: BrowserSidebarReorderGeometry.SelectionControl?, for owner: UUID) {
        geometry.updateSelectionControl(control, for: owner)
    }

    func containsSelectionControl(at point: CGPoint, in space: BrowserSpaceRuntimeAssignment) -> Bool {
        geometry.containsSelectionControl(at: point, in: space)
    }

    func selectionItem(
        at globalPoint: CGPoint,
        in space: BrowserSpaceRuntimeAssignment
    ) -> BrowserSelectionItemID? {
        geometry.selectionItem(at: globalPoint, in: space)
    }

    func setRowSelectionDisabled(
        _ disabled: Bool,
        for itemID: BrowserSidebarReorderItemID,
        in space: BrowserSpaceRuntimeAssignment,
        owner: UUID
    ) {
        geometry.setRowSelectionDisabled(disabled, for: itemID, in: space, owner: owner)
    }

    func auxiliaryClickTabID(
        at globalPoint: CGPoint,
        in space: BrowserSpaceRuntimeAssignment
    ) -> UUID? {
        geometry.auxiliaryClickTabID(at: globalPoint, in: space)
    }

    func register(sidebarViewport frame: CGRect, for id: UUID) {
        geometry.register(sidebarViewport: frame, for: id)
    }

    func removeSidebarViewport(for id: UUID) { geometry.removeSidebarViewport(for: id) }

    /// Registers where the page `id` lays out `space`'s sidebar, the column
    /// a lift over it is aimed at, inside the viewport `sidebarViewportID`
    /// shows it through.
    func register(
        column frame: CGRect, of space: BrowserSpaceRuntimeAssignment, sidebarViewportID: UUID?, for id: UUID
    ) {
        geometry.register(column: frame, of: space, sidebarViewportID: sidebarViewportID, for: id)
    }

    func removeColumn(for id: UUID) { geometry.removeColumn(for: id) }

    func removeZone(for id: UUID) { geometry.removeZone(for: id) }
    func register(scrollRegionFrame frame: CGRect, for id: UUID) {
        geometry.register(scrollRegionFrame: frame, for: id)
        if isDragging { aim() }
    }

    func removeScrollRegion(for id: UUID) {
        geometry.removeScrollRegion(for: id)
        if isDragging { aim() }
    }

    func scrollableContentDidMove(in id: UUID, by offsetY: CGFloat) {
        scrollableContentDidMove(in: id, by: CGSize(width: 0, height: offsetY))
    }

    /// Moves what scrolls in the region `id` by `offset` while a lift holds
    /// it still, as a strip across scrolls sideways and a list down scrolls
    /// down.
    func scrollableContentDidMove(in id: UUID, by offset: CGSize) {
        guard isDragging, offset != .zero else { return }
        geometry.scrollableContentDidMove(in: id, by: offset)
        aim(contentMoved: true)
    }

    /// Whether the lift is aimed into `space`'s pinned tiles, where it
    /// would be taken.
    func aimsIntoPins(of space: BrowserSpaceRuntimeAssignment) -> Bool {
        guard let insertion = resolvedTarget?.insertion else { return false }
        return insertion.spaceID == space.spaceID && !insertion.arrangement.givesWay && constraintMessage == nil
    }

    /// How `space`'s pinned grid lays out the tiles `ids` while a lift is in
    /// flight: without the lifted tiles in the Space they leave, and with a
    /// slot open where a tile is aimed into it, as the core lays them out.
    func pinnedLayout(ids: [BrowserSidebarReorderItemID], in space: BrowserSpaceRuntimeAssignment)
        -> BrowserPinnedTabReorderLayout
    {
        var result = BrowserPinnedTabReorderLayout(ids: ids)
        guard let slots = pinSlots[space.spaceID] else { return result }
        result.liftedIDs = Set(slots.liftedIDs.map(BrowserSidebarReorderItemID.init))
        if let id = lift?.item.id, result.liftedIDs.contains(id) { result.liftedID = id }
        result.insertionIndex = slots.insertionIndex
        return result
    }

    /// `space`'s pinned grid as the lift lays it out, and where it stands,
    /// which the floating lift takes its tile's size and its bounds from.
    private func pinnedGeometry(in space: BrowserSpaceRuntimeAssignment)
        -> (layout: BrowserPinnedTabReorderLayout, frame: CGRect)?
    {
        guard let lift else { return nil }
        let source = layout?.sourceFrame.rect ?? .zero
        // The dragged row can leave its list's run of rows before the grid
        // takes it.
        let column =
            space == lift.item.spaceAssignment
            ? frame(ofRow: lift.item.id, in: space) ?? source : geometry.column(of: space) ?? source
        guard !column.isEmpty else { return nil }
        let section = BrowserSidebarReorderSection.tabs(placement: .pinned, folderID: nil)
        guard let zone = geometry.restingZone(for: section, in: space, inColumn: column) else { return nil }
        // The tiles in reading order: along each line, then line by line.
        let pinned = registeredRows(in: space).filter { $0.section == section }
            .sorted { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }.map(\.id)
        return (
            zone.pinnedArrangement.arranging(
                pinnedLayout(ids: pinned, in: space).applyingPreferences(
                    width: zone.frame.width, touch: zone.supportsTouch)), zone.frame
        )
    }

    func register(
        splitCardFrame frame: CGRect,
        for tabID: UUID,
        in space: BrowserSpaceRuntimeAssignment,
        owner: UUID
    ) {
        geometry.register(splitCardFrame: frame, for: tabID, in: space, owner: owner)
    }

    func removeSplitCardFrame(for tabID: UUID, owner: UUID) {
        geometry.removeSplitCardFrame(for: tabID, owner: owner)
    }

    func frame(ofRow id: BrowserSidebarReorderItemID, in space: BrowserSpaceRuntimeAssignment) -> CGRect? {
        geometry.row(id, in: space)?.row.frame
    }

    /// Every row `space`'s page lays out, nested ones too, where it rests.
    func restingRows(in space: BrowserSpaceRuntimeAssignment) -> [BrowserSidebarReorderRow] {
        geometry.rows(in: space).values.map(\.row)
    }

    // MARK: - Drag lifecycle
    func stage(
        item: BrowserSidebarReorderItem,
        section: BrowserSidebarReorderSection,
        plan: BrowserSidebarLiftPlan? = nil
    ) {
        cancel()
        sessionGeneration &+= 1
        stagedLift = (item, section, plan)
        armStagedLiftExpiration()
    }

    private func armStagedLiftExpiration() {
        stagedLiftExpirationTask?.cancel()
        let delay = stagedLiftExpiration
        let clock = clock
        stagedLiftExpirationTask = Task { @MainActor [weak self] in
            try? await clock.sleep(for: delay)
            guard !Task.isCancelled, let self else { return }
            stagedLiftExpirationTask = nil
            guard lift == nil else { return }
            stagedLift = nil
        }
    }

    private func cancelStagedLiftExpiration() {
        stagedLiftExpirationTask?.cancel()
        stagedLiftExpirationTask = nil
    }

    func begin(
        item: BrowserSidebarReorderItem,
        section: BrowserSidebarReorderSection,
        at pointer: CGPoint,
        plan: BrowserSidebarLiftPlan? = nil
    ) {
        pointerContinuation = nil
        lastPointerEvent = nil
        if stagedLift?.item.id != item.id || stagedLift?.section != section {
            sessionGeneration &+= 1
        }
        if let id = landingPreview?.landing?.id { finishLanding(id) }
        geometry.freezeScrollOrigins()
        let registered = geometry.row(item.id, in: item.spaceAssignment)?.row
        let frame = registered?.frame
        let rowIDs = item.selectionRowIDs
        lift = Lift(
            item: item,
            section: section,
            rowSize: frame?.size ?? .zero,
            grabOffset: CGSize(
                width: pointer.x - (frame?.minX ?? pointer.x),
                height: pointer.y - (frame?.minY ?? pointer.y)
            ),
            previewRows: item.selection == nil
                ? folderPreviewRows(for: item)
                : selectionRows(in: item.spaceAssignment).filter { rowIDs.contains($0.id) },
            plan: plan,
            rowIDs: rowIDs,
            carried: plan?.lift(
                of: item, from: section, holder: registered?.holder, arrangement: registered?.arrangement)
        )
        stagedLift = nil
        cancelStagedLiftExpiration()
        show(nil)
        self.pointer = pointer
        aim()
        notifyPointerObservers()
    }

    func folderPreviewRows(for item: BrowserSidebarReorderItem) -> [BrowserSidebarReorderRow] {
        guard case .folder = item, let frame = frame(ofRow: item.id, in: item.spaceAssignment) else { return [] }
        return registeredRows(in: item.spaceAssignment)
            .filter { $0.id != item.id && frame.contains($0.frame) && $0.frame.minY > frame.minY }
            .sorted { $0.frame.minY < $1.frame.minY }
            .map { row in
                row.placed(at: row.frame.offsetBy(dx: -frame.minX, dy: -frame.minY))
            }
    }

    func update(pointer: CGPoint) {
        if lift == nil, let staged = stagedLift {
            begin(item: staged.item, section: staged.section, at: pointer, plan: staged.plan)
        }
        guard lift != nil else { return }
        self.pointer = pointer
        awaitRest()
        aim()
        notifyPointerObservers()
    }

    /// Starts waiting for the pointer to rest wherever it moved past the
    /// stillness it is allowed, and aims again once it has.
    private func awaitRest() {
        if let restAnchor, hypot(pointer.x - restAnchor.x, pointer.y - restAnchor.y) <= Self.restStillness { return }
        restAnchor = pointer
        rests = false
        restTask?.cancel()
        let clock = clock
        restTask = Task { @MainActor [weak self] in
            try? await clock.sleep(for: Self.restDelay)
            guard !Task.isCancelled, let self, lift != nil else { return }
            rests = true
            aim()
        }
    }

    /// Stops waiting for the pointer to rest.
    private func stopAwaitingRest() {
        restTask?.cancel()
        restTask = nil
        restAnchor = nil
        rests = false
    }

    /// Asks the core where the lift aims with the pointer where it is, after
    /// the content under it scrolled when `contentMoved`, over what the
    /// sidebar measured, and shows its answer. A lift with no plan aims
    /// nowhere.
    private func aim(contentMoved: Bool = false) {
        guard let lift, let plan = lift.plan, let carried = lift.carried,
            let next = plan.aim(
                carried, over: geometry.scene(metrics: Self.metrics), at: pointer, contentMoved: contentMoved,
                rests: rests, from: carry)
        else { return }
        show(next)
    }

    /// Captures the projected slot and keeps the art while the core places the lift.
    func prepareLanding() -> BrowserSidebarFloatingLift? {
        guard constraintMessage == nil, var preview = liftPreview, let frame = landingFrame, !frame.isEmpty
        else { return nil }
        let landing = BrowserSidebarReorderLanding(frame: frame, joinsSurface: resolvedTarget?.landsOnSurface == true)
        // Floated parts go back into their row as the lift lands.
        preview.floatingParts = nil
        guard landingPresenter?.retainPreview(for: landing, of: preview.item, from: self) == true else { return nil }
        preview.landing = landing
        return preview
    }

    /// The row stays hidden during the flight, in the Space where the core
    /// placed it. A folder or Space button has its own visible surface.
    func land(_ preview: BrowserSidebarFloatingLift, receipt: BrowserSidebarDropReceipt?) {
        guard let landing = preview.landing else { return }
        guard let receipt, landingPresenter?.animateLanding(landing) == true else {
            landingPresenter?.removeLanding(landing.id)
            return
        }
        landingDestination = receipt
        if !landing.joinsSurface {
            for row in preview.previewRows where row.id.folderID != nil && receipt.rows.contains(row.id) {
                landingRowHeights[row.id] = row.frame.height
            }
            if preview.item.id.folderID != nil, receipt.rows.contains(preview.item.id) {
                landingRowHeights[preview.item.id] = preview.sourceSize.height
            }
        }
        landingPreview = preview
        let clock = clock
        let id = landing.id
        landingExpirationTask = Task { [weak self] in
            try? await clock.sleep(for: Self.landingExpiration)
            guard !Task.isCancelled else { return }
            self?.finishLanding(id)
        }
    }

    func end(suppressReleaseActivation: Bool = true) -> BrowserSidebarReorderDrop? {
        defer {
            pointerContinuation = nil
            lastPointerEvent = nil
            if lift != nil, suppressReleaseActivation { suppressActivation() }
            lift = nil
            geometry.unfreezeScrollOrigins()
            geometry.registerHeld()
            stagedLift = nil
            cancelStagedLiftExpiration()
            stopAwaitingRest()
            show(nil)
        }
        guard constraintMessage == nil, let lift, let plan = lift.plan, let place = carry?.place else { return nil }
        return BrowserSidebarReorderDrop(item: lift.item, place: place, plan: plan)
    }

    func cancel(session: BrowserDragSessionToken) {
        guard sessionToken == session else { return }
        cancel()
    }

    func cancel() {
        pointerContinuation = nil
        lastPointerEvent = nil
        if let id = landingPreview?.landing?.id { finishLanding(id) }
        if lift != nil { suppressActivation() }
        lift = nil
        geometry.unfreezeScrollOrigins()
        geometry.registerHeld()
        stagedLift = nil
        cancelStagedLiftExpiration()
        stopAwaitingRest()
        show(nil)
    }

    func yieldToCompetingInteraction() {
        cancel()
    }

    func suppressActivation() {
        isSuppressingActivation = true
        activationSuppressionTask?.cancel()
        activationSuppressionTask = Task { @MainActor [weak self] in
            try? await Task.sleep(
                for: Self.activationSuppression
            )
            guard !Task.isCancelled else { return }
            self?.isSuppressingActivation = false
        }
    }

    // MARK: - Displacement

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

    /// The landing among the rows of a list of `space`'s sidebar the lift
    /// aims at, or nil while it aims elsewhere.
    private func sidebarInsertion(in space: BrowserSpaceRuntimeAssignment) -> CarryInsert? {
        guard let insertion = resolvedTarget?.insertion, insertion.spaceID == space.spaceID, insertion.holder == nil
        else { return nil }
        return insertion
    }

    // MARK: - Drop indicator
    func indicator(
        for id: BrowserSidebarReorderItemID, in space: BrowserSpaceRuntimeAssignment
    ) -> BrowserSidebarReorderIndicator? {
        guard lift?.item.id != id, let insertion = sidebarInsertion(in: space), let side = marker?.side(of: id)
        else { return nil }
        return BrowserSidebarReorderIndicator(side: side, flowsHorizontally: insertion.arrangement.runsAcross)
    }

    func emptySectionIndicator(
        for section: BrowserSidebarReorderSection, in space: BrowserSpaceRuntimeAssignment
    ) -> BrowserSidebarReorderIndicator? {
        guard lift != nil, let insertion = sidebarInsertion(in: space), insertion.section == section.carrySection,
            marker == .emptySection
        else { return nil }
        return BrowserSidebarReorderIndicator(side: .before, flowsHorizontally: section.flowsHorizontally)
    }

    func isTargetedFolder(_ folderID: UUID) -> Bool {
        targetedFolderID == folderID
    }

    // MARK: - Morphing

    /// The shape the lift takes over what it aims at, as the core says, or
    /// nil for a lift that keeps its own art.
    var liftTargetShape: BrowserTabDragPreviewShape? {
        lift == nil ? nil : previewShape
    }

    var liftPreview: BrowserSidebarFloatingLift? {
        if let landingPreview { return landingPreview }
        guard let lift else { return nil }
        let shape = previewShape ?? .row
        let pinned =
            shape == .pinnedTile || lift.section.usesGridOrdering
            ? targetSpace.flatMap(pinnedGeometry(in:)) : nil
        var previewGrid = pinned?.layout
        if shape == .pinnedTile, previewGrid?.insertionIndex == nil { previewGrid?.insertionIndex = 0 }
        let pinnedSize =
            pinned.flatMap { previewGrid?.frame(for: .gap, in: $0.frame)?.size }
            ?? BrowserTabDragPreviewLayout.pinnedSize
        return BrowserSidebarFloatingLift(
            item: lift.item,
            shape: shape,
            progress: shape == .row ? 0 : 1,
            pointer: pointer,
            grabOffset: lift.grabOffset,
            rowWidth: lift.section.usesGridOrdering
                ? pinned?.frame.width ?? BrowserTabDragPreviewLayout.defaultRowWidth
                : max(lift.rowSize.width, 1),
            sourceSize: lift.rowSize,
            previewRows: lift.previewRows,
            pinnedTileSize: pinnedSize,
            sidebarBounds: pinned?.frame,
            contentIndent: contentIndent(of: lift.section, in: lift.item.spaceAssignment),
            constraintMessage: constraintMessage,
            dropPart: constraintMessage == nil ? tabDropHighlight?.litPart : nil,
            floatingParts: constraintMessage == nil ? floatingTabDrop : nil
        )
    }

    /// How far a row in `section` of `space` moves its icon and title in for
    /// the folders around it, as the sidebar lays the row out.
    func contentIndent(
        of section: BrowserSidebarReorderSection, in space: BrowserSpaceRuntimeAssignment
    ) -> CGFloat {
        var depth = 0
        var visited: Set<UUID> = []
        var parent = section.parentFolderID
        while let id = parent, visited.insert(id).inserted {
            depth += 1
            parent = geometry.row(.folder(id), in: space)?.row.section.parentFolderID
        }
        return BrowserFolderLayout.rowContentIndent(depth: depth)
    }

    /// Where a lift let go now settles: where the core lands it, or else
    /// the surface it lands on, such as a Space's segment; a lift with no
    /// plan settles back where it stood.
    private var landingFrame: CGRect? {
        guard let lift else { return nil }
        guard let carry else { return frame(ofRow: lift.item.id, in: lift.item.spaceAssignment) }
        if let landing = carry.landing { return landing.rect }
        guard let surface = resolvedTarget?.surfaceZone else { return nil }
        return geometry.resolvedZones.first { $0.zone.target.carry == surface && $0.zone.frame.contains(pointer) }?
            .zone.frame
    }
}

/// A lift released where the core may take it: what was lifted, where the
/// core lands it, and the plan it carried.
struct BrowserSidebarReorderDrop: Equatable, Sendable {
    let item: BrowserSidebarReorderItem
    let place: SidebarLandingPlace
    let plan: BrowserSidebarLiftPlan
}
