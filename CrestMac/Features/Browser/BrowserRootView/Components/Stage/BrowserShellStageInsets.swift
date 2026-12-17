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
    /// How far down from the page's top presses reach the bars rather than
    /// the page: a bar that hides until pointed at takes only a strip along
    /// the edge while it hides, and its whole height while it shows.
    let topReach: CGFloat
    /// How far up from the page's bottom presses reach the bars.
    let bottomReach: CGFloat
    /// The narrowest the page gets: the window keeps at least the sides and
    /// this much between them. Zero leaves the window's own minimum.
    let pageFloor: CGFloat

    // MARK: - Initializers

    init(
        top: CGFloat, bottom: CGFloat, secondaryWidth: CGFloat, topReach: CGFloat? = nil, bottomReach: CGFloat? = nil,
        pageFloor: CGFloat = 0
    ) {
        self.top = top
        self.bottom = bottom
        self.secondaryWidth = secondaryWidth
        self.topReach = topReach ?? top
        self.bottomReach = bottomReach ?? bottom
        self.pageFloor = pageFloor
    }
}
