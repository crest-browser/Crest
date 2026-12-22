import Foundation

/// How a row edits what its menu is for where it stands: a surface that has
/// none, such as a strip's chip, leaves the rows that need it out.
struct BrowserSidebarMenuEditing {
    // MARK: - Variables

    let rename: () -> Void
    let changeIcon: () -> Void
    /// Opens the picker of a folder's or split's color; a tab has none.
    var changeColor: () -> Void = {}
    /// Shows a folder just made inside this one and starts naming it.
    var nameNestedFolder: (UUID) -> Void = { _ in }
}
