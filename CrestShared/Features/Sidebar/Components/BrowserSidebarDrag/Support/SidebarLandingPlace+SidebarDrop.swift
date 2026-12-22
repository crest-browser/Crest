import Foundation

extension SidebarListGap {
    // MARK: - Variables

    /// The other Space whose list the drop lands in, which the window lays
    /// out beside the lift's own and never follows it to.
    var receivingSpaceID: UUID? { spaceID }

    /// A gap in a list follows the lift to no Space.
    var followedSpaceID: UUID? { nil }

    // MARK: - Actions - Pinning

    /// The Space whose pinned tabs the drop pins into, the lift's own,
    /// `liftSpaceID`, where the gap names none.
    func pinnedSpaceID(liftedIn liftSpaceID: UUID) -> UUID? {
        section == .pinned ? spaceID ?? liftSpaceID : nil
    }
}

extension SidebarSpaceTile {
    // MARK: - Variables

    var receivingSpaceID: UUID? { nil }

    /// The Space the drop moves the lift to, which the window follows when
    /// it shows the lift's Space.
    var followedSpaceID: UUID? { spaceID }

    // MARK: - Actions - Pinning

    func pinnedSpaceID(liftedIn liftSpaceID: UUID) -> UUID? { nil }
}

extension SidebarSplitSlot {
    // MARK: - Variables

    var receivingSpaceID: UUID? { nil }

    var followedSpaceID: UUID? { nil }

    // MARK: - Actions - Pinning

    func pinnedSpaceID(liftedIn liftSpaceID: UUID) -> UUID? { nil }
}

extension SidebarTabCentre {
    // MARK: - Variables

    var receivingSpaceID: UUID? { nil }

    var followedSpaceID: UUID? { nil }

    // MARK: - Actions - Pinning

    func pinnedSpaceID(liftedIn liftSpaceID: UUID) -> UUID? { nil }
}

extension SidebarTabSide {
    // MARK: - Variables

    var receivingSpaceID: UUID? { nil }

    var followedSpaceID: UUID? { nil }

    // MARK: - Actions - Pinning

    func pinnedSpaceID(liftedIn liftSpaceID: UUID) -> UUID? { nil }
}

extension SidebarLandingPlace {
    // MARK: - Variables

    /// The other Space whose list the drop lands in, beside the lift's own,
    /// or nil for one in the lift's Space or in no list.
    var receivingSpaceID: UUID? {
        switch self {
        case .sidebarListGap(let place): place.receivingSpaceID
        case .sidebarSpaceTile(let place): place.receivingSpaceID
        case .sidebarSplitSlot(let place): place.receivingSpaceID
        case .sidebarTabCentre(let place): place.receivingSpaceID
        case .sidebarTabSide(let place): place.receivingSpaceID
        }
    }

    /// The Space the drop moves the lift to through its segment, or nil.
    var followedSpaceID: UUID? {
        switch self {
        case .sidebarListGap(let place): place.followedSpaceID
        case .sidebarSpaceTile(let place): place.followedSpaceID
        case .sidebarSplitSlot(let place): place.followedSpaceID
        case .sidebarTabCentre(let place): place.followedSpaceID
        case .sidebarTabSide(let place): place.followedSpaceID
        }
    }

    // MARK: - Actions - Pinning

    /// The Space whose pinned tabs the drop pins into, for a lift made in the
    /// Space `liftSpaceID`, or nil for a drop that pins nothing.
    func pinnedSpaceID(liftedIn liftSpaceID: UUID) -> UUID? {
        switch self {
        case .sidebarListGap(let place): place.pinnedSpaceID(liftedIn: liftSpaceID)
        case .sidebarSpaceTile(let place): place.pinnedSpaceID(liftedIn: liftSpaceID)
        case .sidebarSplitSlot(let place): place.pinnedSpaceID(liftedIn: liftSpaceID)
        case .sidebarTabCentre(let place): place.pinnedSpaceID(liftedIn: liftSpaceID)
        case .sidebarTabSide(let place): place.pinnedSpaceID(liftedIn: liftSpaceID)
        }
    }
}
