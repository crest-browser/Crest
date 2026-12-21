import CoreGraphics
import Foundation

/// What one lift carries from its start to its drop: what it lifts, as the
/// core reads a sidebar selection, where the core would let it land, asked
/// once as the lift begins, and the core that aims it as it moves. A drop can
/// still be refused when it lands, since the session can change while the
/// lift is held; its commit decides.
struct BrowserSidebarLiftPlan: Equatable, Sendable {
    // MARK: - Variables

    let selection: TabSelection
    let selectionRevision: Int?
    /// Every list, Space and open tab the lift may reach, and whether it may
    /// join the cards on show.
    let targets: DropTargetList
    /// The core that aims the lift, in the workspace `workspaceID` and the
    /// window `windowID`.
    private let core: CrestCore
    private let workspaceID: UUID
    private let windowID: UUID

    // MARK: - Initializers

    /// The plan for a lift in `browser`'s window.
    @MainActor
    init(selection: TabSelection, targets: DropTargetList, selectionRevision: Int?, browser: BrowserStore) {
        self.selection = selection
        self.selectionRevision = selectionRevision
        self.targets = targets
        core = browser.core
        workspaceID = browser.family.workspaceID
        windowID = browser.windowID
    }

    // MARK: - Actions - Aiming

    /// What the core carries lifting `item` from `section`.
    func lift(of item: BrowserSidebarReorderItem, from section: BrowserSidebarReorderSection) -> CarryLift {
        CarryLift(
            item: item.carried, spaceID: item.spaceAssignment.spaceID, section: section.carrySection, holder: nil,
            arrangement: section.arrangement, picks: item.selection?.selected, selection: selection, targets: targets)
    }

    /// Where the core aims `lift` over `scene` with the pointer at `pointer`,
    /// after the content under it scrolled when `contentMoved`, from the
    /// carry `previous`, or as it begins when that is nil; nil when the core
    /// cannot answer.
    func aim(
        _ lift: CarryLift, over scene: CarryScene, at pointer: CGPoint, contentMoved: Bool, from previous: CarryState?
    ) -> CarryState? {
        try? core.query(
            AimCarry(
                workspaceID: workspaceID, windowID: windowID, lift: lift, scene: scene, pointer: CarryPoint(pointer),
                contentMoved: contentMoved, previous: previous?.seed))
    }

    // MARK: - Actions - Equality

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.selection == rhs.selection && lhs.targets == rhs.targets
    }
}
