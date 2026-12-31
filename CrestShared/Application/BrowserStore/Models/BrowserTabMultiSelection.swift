import Foundation
import Observation

/// Window-local selection, separate from the tab whose page is active. The
/// core says what each click and key picks; the picks are this window's own
/// and it keeps none of them. Each item's
/// membership is observed on its own, so selecting a row redraws that row and
/// no list, and a row asks whether the selection is engaged only while it is
/// selected. Every value is stored before it is announced; see
/// `BrowserStoreFirstObservable`.
@Observable
@MainActor
final class BrowserTabMultiSelection {
    // MARK: - Static Variables

    private static let empty = SidebarSelection(picked: [], anchor: nil, focus: nil, isEngaged: false, rangeBase: nil)

    // MARK: - Variables

    @ObservationIgnored private let core: CrestCore
    /// Which items are selected, each observed on its own.
    @ObservationIgnored private let members = ObservedSet<BrowserSelectionItemID>()
    /// Advances with every change of which items are selected, for the few
    /// readers that read the whole set.
    private var revision: Int {
        get { observed(\.revisionStorage, as: \.revision) }
        set { publish(newValue, into: \.revisionStorage, as: \.revision) }
    }
    @ObservationIgnored private var revisionStorage = 0

    /// The selected items. Reading them observes every change of the selection;
    /// a row reads `contains(_:)` instead.
    var selectedItems: Set<BrowserSelectionItemID> {
        _ = revision
        return members.members
    }
    private(set) var focusedItem: BrowserSelectionItemID? {
        get { observed(\.focusedItemStorage, as: \.focusedItem) }
        set { publish(newValue, into: \.focusedItemStorage, as: \.focusedItem) }
    }
    @ObservationIgnored private var focusedItemStorage: BrowserSelectionItemID?
    private(set) var isEngaged: Bool {
        get { observed(\.isEngagedStorage, as: \.isEngaged) }
        set { publish(newValue, into: \.isEngagedStorage, as: \.isEngaged) }
    }
    @ObservationIgnored private var isEngagedStorage = false
    /// Whether the window picks in a mode of its own, where a tap picks a row
    /// rather than opening it. The mode holds on while nothing is picked, and
    /// ends as the selection is cleared.
    private(set) var isPicking: Bool {
        get { observed(\.isPickingStorage, as: \.isPicking) }
        set { publish(newValue, into: \.isPickingStorage, as: \.isPicking) }
    }
    @ObservationIgnored private var isPickingStorage = false
    var ownsKeyboardFocus: Bool {
        get { observed(\.ownsKeyboardFocusStorage, as: \.ownsKeyboardFocus) }
        set { publish(newValue, into: \.ownsKeyboardFocusStorage, as: \.ownsKeyboardFocus) }
    }
    @ObservationIgnored private var ownsKeyboardFocusStorage = false
    /// Whether the arrow keys brought the focus where it is, rather than a
    /// click, an accessibility action or a command that selected the item.
    private(set) var isFocusMovedByKeys: Bool {
        get { observed(\.isFocusMovedByKeysStorage, as: \.isFocusMovedByKeys) }
        set { publish(newValue, into: \.isFocusMovedByKeysStorage, as: \.isFocusMovedByKeys) }
    }
    @ObservationIgnored private var isFocusMovedByKeysStorage = false
    /// What the person is told of an action on the selection the core refused.
    var message: String? {
        get { observed(\.messageStorage, as: \.message) }
        set { publish(newValue, into: \.messageStorage, as: \.message) }
    }
    @ObservationIgnored private var messageStorage: String?
    private(set) var rejectedPinnedIDs: Set<UUID> {
        get { observed(\.rejectedPinnedIDsStorage, as: \.rejectedPinnedIDs) }
        set { publish(newValue, into: \.rejectedPinnedIDsStorage, as: \.rejectedPinnedIDs) }
    }
    @ObservationIgnored private var rejectedPinnedIDsStorage: Set<UUID> = []
    private(set) var pinnedRejectionGeneration: Int {
        get { observed(\.pinnedRejectionGenerationStorage, as: \.pinnedRejectionGeneration) }
        set { publish(newValue, into: \.pinnedRejectionGenerationStorage, as: \.pinnedRejectionGeneration) }
    }
    @ObservationIgnored private var pinnedRejectionGenerationStorage = 0
    /// User transitions invalidate actions captured by an earlier press.
    @ObservationIgnored private(set) var interactionRevision = 0
    /// Pass the answer straight back on the next step. Rows observe only their own marks.
    @ObservationIgnored private(set) var current = BrowserTabMultiSelection.empty
    /// The items a row's menu let go as it opened, and the interaction they
    /// went with.
    @ObservationIgnored private var released: (items: [CarryRowId], revision: Int)?

    // MARK: - Initializers

    init(core: CrestCore) {
        self.core = core
    }

    // MARK: - Actions - Reading

    /// Whether the selection holds the item while it is engaged. Reading it
    /// observes only the item's own membership, and whether the selection is
    /// engaged only while the item is a member.
    func contains(_ id: BrowserSelectionItemID) -> Bool { members.contains(id) && isEngaged }

    func contains(_ id: UUID) -> Bool { contains(.tab(id)) }

    // MARK: - Actions - Selecting

    /// A shift click ranges from the anchor, or from `activeItem` when no
    /// anchor is set, such as right after a tab was opened or activated.
    func click(
        _ id: BrowserSelectionItemID, units: [SelectableRow], command: Bool = false, shift: Bool = false,
        activeItem: BrowserSelectionItemID? = nil
    ) {
        guard units.contains(where: { $0.items.contains(id.row) }) else { return }
        act(.pickRow(PickRow(row: id.row, toggles: command, extends: shift)), over: units, activeItem: activeItem)
    }

    func selectAll(units: [SelectableRow], sections: Set<TabPlacement>? = nil) {
        act(.pickEveryRow(PickEveryRow(sections: sections.map(Array.init))), over: units)
    }

    /// What a completed move or copy left selected, even before those rows appear.
    func reselect(_ items: [BrowserSelectionItemID]) {
        act(.reselectRows(ReselectRows(items: items.map(\.row))), over: [])
    }

    /// Moves focus by the step the core bound to the key.
    func step(
        _ step: StepRow, units: [SelectableRow], activeItem: BrowserSelectionItemID?
    ) {
        act(.stepRow(step), over: units, activeItem: activeItem, byKeys: true)
    }

    // MARK: - Actions - Picking

    /// Starts picking in a mode of its own, with nothing picked but what the
    /// person had selected already.
    func beginPicking() {
        guard !isPicking else { return }
        interactionRevision &+= 1
        var picking = current
        picking.rangeBase = nil
        if !picking.isEngaged { picking.picked = [] }
        picking.isEngaged = true
        keep(picking)
        isPicking = true
    }

    /// A sweep starts each step from its original picks. Only a change of
    /// membership supersedes an action the person took on those picks.
    func pick(_ pick: SidebarPick, in browser: BrowserStore, from base: SidebarSelection? = nil) {
        guard isPicking, let space = browser.shownSpace,
            let next = try? core.query(
                PickSidebarItems(
                    workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: space.id,
                    profileID: space.profileID, current: base ?? current, pick: pick)),
            next.isEngaged
        else { return }
        keep(next, picking: true)
    }

    // MARK: - Actions - Following

    /// Keeps only the items the sidebar still shows, and never part of a unit
    /// that changed under the selection. Picking in a mode of its own ends
    /// once all it had picked is gone.
    func reconcile(units: [SelectableRow]) {
        let hadPicks = !current.picked.isEmpty
        guard hadPicks || current.anchor != nil || current.focus != nil || current.rangeBase != nil else { return }
        take(.keepListedRows(KeepListedRows()), over: units)
        if isPicking, hadPicks, current.picked.isEmpty { clear() }
    }

    func clear() {
        interactionRevision &+= 1
        keep(Self.empty)
        isPicking = false
        ownsKeyboardFocus = false
        isFocusMovedByKeys = false
    }

    /// Lets the selection go as the menu of a row outside it opens, whose Add
    /// to Selection has it back.
    func release() {
        let items = isEngaged ? current.picked : []
        clear()
        released = items.isEmpty ? nil : (items, interactionRevision)
    }

    /// Adds the item whose menu this was chosen in, as a Command click does,
    /// to the selection that menu let go.
    func add(_ id: BrowserSelectionItemID, units: [SelectableRow]) {
        if let released, released.revision == interactionRevision {
            var restored = current
            restored.picked = released.items
            keep(restored)
        }
        released = nil
        click(id, units: units, command: true)
    }

    /// Forgets the row a plain press marked for a later Command or Shift click,
    /// once the press turned out to carry it: nothing shows that row picked.
    func forgetPress() {
        guard !isEngaged else { return }
        clear()
    }

    /// Shakes the pins `ids`, which have no room for one more.
    func shake(pins ids: [UUID]) {
        rejectedPinnedIDs = Set(ids)
        pinnedRejectionGeneration &+= 1
    }

    /// Lets go of the pins the core left behind, and shakes them.
    func releasePinnedTabs(_ ids: [UUID], keeping remaining: [UUID], units: [SelectableRow]) {
        interactionRevision &+= 1
        shake(pins: ids)
        let pins = ids.map { BrowserSelectionItemID.tab($0).row }
        take(
            .letRowsGo(LetRowsGo(rows: pins, next: remaining.first.map { BrowserSelectionItemID.tab($0).row })),
            over: units)
    }

    // MARK: - Actions - Stepping

    /// The window owns focus and the revision that protects it from a late reply.
    private func act(
        _ step: SelectionStep, over units: [SelectableRow], activeItem: BrowserSelectionItemID? = nil,
        byKeys: Bool = false
    ) {
        interactionRevision &+= 1
        take(step, over: units, activeItem: activeItem)
        ownsKeyboardFocus = true
        isFocusMovedByKeys = byKeys
    }

    private func take(
        _ step: SelectionStep, over units: [SelectableRow], activeItem: BrowserSelectionItemID? = nil
    ) {
        guard
            let next = try? core.query(
                StepSidebarSelection(rows: units, current: current, step: step, shown: activeItem?.row))
        else { return }
        keep(next)
    }

    private func keep(_ next: SidebarSelection, picking: Bool = false) {
        let items = Set(next.picked.map(BrowserSelectionItemID.init))
        let changed = items != members.members
        if picking && changed { interactionRevision &+= 1 }
        current = next
        focusedItem = next.focus.map(BrowserSelectionItemID.init)
        if changed {
            members.replace(with: items)
            revision &+= 1
        }
        isEngaged = next.isEngaged
    }
}

extension BrowserTabMultiSelection: BrowserStoreFirstObservable {}
