import Foundation

typealias BrowserTabRuntimeAssignment = TabPageAssignment

extension TabPageAssignment: Hashable {
    // MARK: - Variables

    /// Where the tab's Space lives: its identity and profile.
    var spaceAssignment: BrowserSpaceRuntimeAssignment {
        BrowserSpaceRuntimeAssignment(spaceID: spaceID, profileID: profileID)
    }

    // MARK: - Actions - Hashing

    func hash(into hasher: inout Hasher) {
        hasher.combine(tabID)
        hasher.combine(spaceID)
        hasher.combine(profileID)
    }
}
