import Foundation

/// What one lift carries from its start to its drop: what it lifts, as the
/// core reads a sidebar selection, and where the core would let it land. The
/// lists, Spaces and cards it may reach are asked once as the lift begins;
/// whether a drop lands in a list or on a Space is asked the first time the
/// lift reaches it, so a lift pays only for the targets it visits. A drop can
/// still be refused when it lands, since the session can change while the lift
/// is held; its commit decides.
struct BrowserSidebarLiftPlan: Equatable, Sendable {
    // MARK: - Variables

    let selection: TabSelection
    let selectionRevision: Int?
    /// Every list, Space and open tab the lift may reach, and whether it may
    /// join the cards on show, or nil when the core could not answer.
    let targets: DropTargetList?
    /// The core's answer for each list or Space the lift reached, or nil for a
    /// plan that never asks, which lets every listed drop land.
    private let refusals: BrowserSidebarDropRefusals?

    // MARK: - Initializers

    init(
        selection: TabSelection, targets: DropTargetList?, refusals: BrowserSidebarDropRefusals? = nil,
        selectionRevision: Int? = nil
    ) {
        self.selection = selection
        self.selectionRevision = selectionRevision
        self.targets = targets
        self.refusals = refusals
    }

    // MARK: - Actions - Targets

    /// What the core says of dropping the lift on `target`: whether it may
    /// land there, the rule that refuses it, or that the core offers no such
    /// target for this lift at all.
    @MainActor
    func verdict(on target: BrowserSidebarReorderTarget) -> BrowserSidebarDropVerdict {
        guard let targets else { return .unavailable }
        if let refusal = targets.refusal { return .refused(refusal) }
        return target.kind.verdict(in: self, targets: targets)
    }

    /// The core listed only the pages presented at lift time. A swipe presents
    /// another page whose lists are checked by the same drop query on demand.
    func including(_ lists: [ListDropTarget]) -> Self {
        guard let targets else { return self }
        return Self(
            selection: selection,
            targets: DropTargetList(
                refusal: targets.refusal, lists: targets.lists + lists, spaceIDs: targets.spaceIDs,
                split: targets.split, folderAroundTabIDs: targets.folderAroundTabIDs),
            refusals: refusals, selectionRevision: selectionRevision)
    }

    /// What the core says of dropping the lift into `list`, one it listed, or
    /// that it offers no such list when nil.
    @MainActor
    func verdict(onList list: ListDropTarget?) -> BrowserSidebarDropVerdict {
        guard let list else { return .unavailable }
        guard let refusals else { return .allowed }
        return BrowserSidebarDropVerdict(.some(refusals.refusal(onList: list, selection: selection)))
    }

    /// What the core says of dropping the lift on the Space `destinationID`,
    /// one it listed.
    @MainActor
    func verdict(onSpace destinationID: UUID) -> BrowserSidebarDropVerdict {
        guard let refusals else { return .allowed }
        return BrowserSidebarDropVerdict(.some(refusals.refusal(onSpace: destinationID, selection: selection)))
    }

    /// Whether the core offers a drop on `zone` for this lift, made in the
    /// Space `liftSpaceID`, at all, refused or not. A lift the core refuses
    /// outright is offered everywhere, so the preview can say why wherever it
    /// goes. The cards on show are the one exception: a refused join opens no
    /// placeholder among them, since the columns would make room for a card
    /// that never arrives.
    func offers(_ zone: BrowserSidebarReorderZone, liftedIn liftSpaceID: UUID) -> Bool {
        guard let targets, targets.refusal == nil else { return true }
        return zone.target.isOffered(by: targets, in: zone.space?.spaceID ?? liftSpaceID)
    }

    // MARK: - Actions - Equality

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.selection == rhs.selection && lhs.targets == rhs.targets
    }
}

/// The core's answers for the drops one lift reached: each list or Space is
/// asked once, the first time the lift is over it, and kept for the lift.
@MainActor
final class BrowserSidebarDropRefusals {
    // MARK: - Types

    private enum Target: Hashable {
        case list(TabPlacement, UUID?, UUID)
        case space(UUID)
    }

    // MARK: - Variables

    private weak var browser: BrowserStore?
    private let spaceID: UUID
    private var sessionRevision: BrowserSessionRevision?
    private var answers: [Target: Rejection?] = [:]

    // MARK: - Initializers

    /// Answers for a lift in the sidebar of `browser`'s window, over `spaceID`.
    init(browser: BrowserStore, spaceID: UUID) {
        self.browser = browser
        self.spaceID = spaceID
    }

    // MARK: - Actions - Asking

    func refusal(onList list: ListDropTarget, selection: TabSelection) -> Rejection? {
        answer(.list(list.section, list.folderID, list.spaceID)) { [spaceID] browser in
            PlaceSidebarLift(
                workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: spaceID,
                selection: selection,
                destination: .sidebarListGap(
                    SidebarListGap(
                        section: list.section, folderID: list.folderID, beforeRowID: nil,
                        spaceID: list.spaceID == spaceID ? nil : list.spaceID)))
        }
    }

    func refusal(onSpace destinationID: UUID, selection: TabSelection) -> Rejection? {
        answer(.space(destinationID)) { browser in
            PlaceSidebarLift(
                workspaceID: browser.family.workspaceID, windowID: browser.windowID, spaceID: spaceID,
                selection: selection, destination: .sidebarSpaceTile(SidebarSpaceTile(spaceID: destinationID)))
        }
    }

    private func answer(_ target: Target, drop: (BrowserStore) -> some SessionIntent) -> Rejection? {
        guard let browser else { return nil }
        let revision = browser.sessionRevision
        if sessionRevision != revision {
            answers.removeAll()
            sessionRevision = revision
        }
        if let known = answers[target] { return known }
        let refusal = browser.family.refusal(of: drop(browser), from: browser)
        answers[target] = .some(refusal)
        return refusal
    }
}
