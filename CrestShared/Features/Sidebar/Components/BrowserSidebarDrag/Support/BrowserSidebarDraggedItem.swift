import Foundation

/// What a sidebar lift carries — a tab, a folder or a split group — and how
/// that kind of row reorders on its own. `BrowserSidebarReorderItem` hands its
/// payload over as one of these, so every rule that differs by kind lives on
/// the row it is about.
protocol BrowserSidebarDraggedItem: BrowserPlatformSidebarDraggedItem, Sendable {
    /// The row the item stands for.
    var rowID: BrowserSidebarReorderItemID { get }

    /// The window's selection the lift carries, if it carries one.
    var selection: BrowserCapturedSelection? { get }

    var spaceAssignment: BrowserSpaceRuntimeAssignment { get }

    /// The pick that stands for the row in the window's selection.
    var firstSelectionID: BrowserSelectionItemID? { get }

    /// The row as the core carries it.
    var carried: CarriedItem { get }

    /// Whether a folder's header wears an outline around the whole row when
    /// this item would land inside it.
    var showsFolderNestOutline: Bool { get }

    /// Whether the row still stands in `space` where it was lifted from, in
    /// `section` and inside `parentItemID`'s row.
    @MainActor
    func stands(
        in space: SpaceModel, section: BrowserSidebarReorderSection, parentItemID: BrowserSidebarReorderItemID?
    ) -> Bool
}
