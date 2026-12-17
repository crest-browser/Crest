import SwiftUI

/// What a customized layout takes from the page besides the sidebar: the
/// bars along its top and bottom, and a side across the window from the
/// sidebar. Today's chrome takes none of it.
struct BrowserShellStageInsets: Equatable {
    // MARK: - Static Variables

    static let none = BrowserShellStageInsets(top: 0, bottom: 0, secondaryWidth: 0)

    // MARK: - Variables

    /// The height of the bar along the page's top.
    let top: CGFloat
    /// The height of the bar along the page's bottom.
    let bottom: CGFloat
    /// The width of the side across the window from the sidebar.
    let secondaryWidth: CGFloat
}
