import Foundation

/// How a surface edits what its menu is for where it stands: a sidebar's row
/// in place, a strip's chip in a popover. A menu given none leaves the rows
/// that need it out.
struct BrowserSidebarMenuEditing {
    // MARK: - Variables

    let rename: () -> Void
    let changeIcon: () -> Void
    /// Opens the picker of a folder's or split's color; a tab has none.
    var changeColor: () -> Void = {}
    /// Shows a folder just made inside this one and starts naming it.
    var nameNestedFolder: (UUID) -> Void = { _ in }
}
