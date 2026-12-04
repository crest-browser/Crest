/// Placement selects retention and sync policy; both locations use the same tree.
enum BrowserFolderLocation: String, Codable, Equatable, Sendable, CaseIterable {
    case saved
    case current

    var tabPlacement: TabPlacement { self == .saved ? .saved : .current }

    /// Where the folders of `placement`'s section lie, or nil for a section
    /// that holds none, as the pinned tabs do.
    init?(_ placement: TabPlacement) {
        guard let location = Self.allCases.first(where: { $0.tabPlacement == placement }) else { return nil }
        self = location
    }
}
