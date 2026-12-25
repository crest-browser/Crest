import Foundation
import Observation

/// Window-local selection, separate from the tab whose page is active. The
/// core never sees it; it is this window's sidebar state. Each item's
/// membership is observed on its own, so selecting a row redraws that row and
/// no list, and a row asks whether the selection is engaged only while it is
/// selected. Every value is stored before it is announced; see
/// `BrowserStoreFirstObservable`.
@Observable
@MainActor
final class BrowserTabMultiSelection {
    // MARK: - Variables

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
    private(set) var anchorItem: BrowserSelectionItemID? {
        get { observed(\.anchorItemStorage, as: \.anchorItem) }
        set { publish(newValue, into: \.anchorItemStorage, as: \.anchorItem) }
    }
    @ObservationIgnored private var anchorItemStorage: BrowserSelectionItemID?
    var anchorID: UUID? { anchorItem?.tabID }
    private(set) var focusedItem: BrowserSelectionItemID? {
        get { observed(\.focusedItemStorage, as: \.focusedItem) }
        set { publish(newValue, into: \.focusedItemStorage, as: \.focusedItem) }
    }
    @ObservationIgnored private var focusedItemStorage: BrowserSelectionItemID?
    var focusedID: UUID? { focusedItem?.tabID }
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
    @ObservationIgnored private var rangeBase: Set<BrowserSelectionItemID>?
    /// The items a row's menu let go as it opened, and the interaction they
    /// went with.
    @ObservationIgnored private var released: (items: Set<BrowserSelectionItemID>, revision: Int)?

    // MARK: - Actions - Reading

    /// Whether the selection holds the item while it is engaged. Reading it
    /// observes only the item's own membership, and whether the selection is
    /// engaged only while the item is a member.
    func contains(_ id: BrowserSelectionItemID) -> Bool { members.contains(id) && isEngaged }

    func contains(_ id: UUID) -> Bool { contains(.tab(id)) }

    // MARK: - Actions - Selecting

    /// A shift click ranges from the anchor, or from `activeItem` when no
    /// anchor is set, such as right after a tab was opened or activated.
    /// `byKeys` says the arrow keys chose the item as a click would.
    func click(
        _ id: BrowserSelectionItemID, units: [[BrowserSelectionItemID]], command: Bool = false, shift: Bool = false,
        activeItem: BrowserSelectionItemID? = nil, byKeys: Bool = false
    ) {
        guard let target = units.firstIndex(where: { $0.contains(id) }) else { return }
        interactionRevision &+= 1
        if command || shift { forgetPressAway(from: activeItem, units: units) }
        focusedItem = units[target].first
        ownsKeyboardFocus = true
        isFocusMovedByKeys = byKeys
        if shift, anchorItem == nil, let activeItem, let active = units.first(where: { $0.contains(activeItem) }) {
            // A new anchor starts a new range, never one over a base an earlier anchor left.
            anchorItem = active.first
            rangeBase = nil
        }
        if shift, let anchorItem, let anchor = units.firstIndex(where: { $0.contains(anchorItem) }) {
            if rangeBase == nil { rangeBase = command ? members.members : [] }
            let range = Set(units[min(anchor, target)...max(anchor, target)].flatMap { $0 })
            select((rangeBase ?? []).union(range))
            isEngaged = true
            return
        }
        rangeBase = nil
        anchorItem = units[target].first
        let unit = Set(units[target])
        if command {
            select(unit.isSubset(of: members.members) ? members.members.subtracting(unit) : members.members.union(unit))
        } else {
            select(unit)
        }
        isEngaged = command || shift
    }

    func selectAll(units: [[BrowserSelectionItemID]]) {
        interactionRevision &+= 1
        select(Set(units.flatMap { $0 }))
        anchorItem = units.first?.first
        focusedItem = units.last?.first
        rangeBase = nil
        isEngaged = true
        ownsKeyboardFocus = true
        isFocusMovedByKeys = false
    }

    func selectForKeyboard(_ id: BrowserSelectionItemID, units: [[BrowserSelectionItemID]]) {
        click(id, units: units, byKeys: true)
        isEngaged = true
    }

    // MARK: - Actions - Picking

    /// Starts picking in a mode of its own, with nothing picked but what the
    /// person had selected already.
    func beginPicking() {
        guard !isPicking else { return }
        interactionRevision &+= 1
        rangeBase = nil
        if !isEngaged { select([]) }
        isEngaged = true
        isPicking = true
    }

    /// Takes `items` as all the mode has picked, `item` being the one the
    /// person picked last, which a range begins at.
    func pick(_ items: Set<BrowserSelectionItemID>, at item: BrowserSelectionItemID? = nil) {
        guard isPicking else { return }
        if let item { anchorItem = item }
        guard items != members.members else { return }
        interactionRevision &+= 1
        rangeBase = nil
        select(items)
    }

    // MARK: - Actions - Following

    /// Keeps only the items the sidebar still shows, and never part of a unit
    /// that changed under the selection. Picking in a mode of its own ends
    /// once all it had picked is gone.
    func reconcile(units: [[BrowserSelectionItemID]]) {
        let available = Set(units.flatMap { $0 })
        func reconciled(_ items: Set<BrowserSelectionItemID>) -> Set<BrowserSelectionItemID> {
            Set(units.lazy.filter { items.isSuperset(of: $0) }.joined())
        }
        rangeBase = rangeBase.map(reconciled)
        if let anchorItem, !available.contains(anchorItem) { self.anchorItem = nil }
        if let focusedItem, !available.contains(focusedItem) { self.focusedItem = nil }
        let kept = reconciled(members.members)
        if isPicking, kept.isEmpty, !members.members.isEmpty {
            clear()
        } else {
            select(kept)
        }
    }

    func clear() {
        interactionRevision &+= 1
        select([])
        anchorItem = nil
        focusedItem = nil
        rangeBase = nil
        isEngaged = false
        isPicking = false
        ownsKeyboardFocus = false
        isFocusMovedByKeys = false
    }

    /// Lets the selection go as the menu of a row outside it opens, whose Add
    /// to Selection has it back.
    func release() {
        let items = isEngaged ? members.members : []
        clear()
        released = items.isEmpty ? nil : (items, interactionRevision)
    }

    /// Adds the item whose menu this was chosen in, as a Command click does,
    /// to the selection that menu let go.
    func add(_ id: BrowserSelectionItemID, units: [[BrowserSelectionItemID]]) {
        if let released, released.revision == interactionRevision {
            select(released.items)
            reconcile(units: units)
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

    /// Forgets the tab a plain press marked once another one shows, as after a
    /// move by keys or a menu: the mark was seen only while its tab showed.
    private func forgetPressAway(from activeItem: BrowserSelectionItemID?, units: [[BrowserSelectionItemID]]) {
        guard !isEngaged, let anchorItem, anchorItem.tabID != nil, let activeItem,
            units.first(where: { $0.contains(anchorItem) })?.contains(activeItem) != true
        else { return }
        clear()
    }

    /// Shakes the pins `ids`, which have no room for one more.
    func shake(pins ids: [UUID]) {
        rejectedPinnedIDs = Set(ids)
        pinnedRejectionGeneration &+= 1
    }

    /// Lets go of the pins the core left behind, and shakes them.
    func releasePinnedTabs(_ ids: [UUID], keeping remaining: [UUID]) {
        let pins = Set(ids)
        interactionRevision &+= 1
        rejectedPinnedIDs = pins
        pinnedRejectionGeneration &+= 1
        select(members.members.subtracting(pins.map(BrowserSelectionItemID.tab)))
        rangeBase = nil
        if let anchorID, pins.contains(anchorID) { anchorItem = remaining.first.map(BrowserSelectionItemID.tab) }
        if let focusedID, pins.contains(focusedID) { focusedItem = remaining.first.map(BrowserSelectionItemID.tab) }
    }

    func click(_ id: UUID, units: [[BrowserSelectionItemID]], command: Bool = false, shift: Bool = false) {
        click(.tab(id), units: units, command: command, shift: shift)
    }

    func click(_ id: UUID, units: [[UUID]], command: Bool = false, shift: Bool = false) {
        click(.tab(id), units: units.map { $0.map(BrowserSelectionItemID.tab) }, command: command, shift: shift)
    }

    func selectAll(units: [[UUID]]) { selectAll(units: units.map { $0.map(BrowserSelectionItemID.tab) }) }
    func reconcile(units: [[UUID]]) { reconcile(units: units.map { $0.map(BrowserSelectionItemID.tab) }) }
    func selectForKeyboard(_ id: UUID, units: [[UUID]]) {
        selectForKeyboard(.tab(id), units: units.map { $0.map(BrowserSelectionItemID.tab) })
    }

    /// Takes a whole new set of selected items, announcing only the items that
    /// joined or left, and the change to the whole set's readers.
    private func select(_ items: Set<BrowserSelectionItemID>) {
        guard items != members.members else { return }
        members.replace(with: items)
        revision &+= 1
    }
}

extension BrowserTabMultiSelection: BrowserStoreFirstObservable {}
