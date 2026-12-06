import CoreGraphics

/// The geometry of the Site Controls trigger and of the extension tiles an
/// engine adds to Site Controls, which otherwise take the tiles' height and
/// spacing from `SiteControlsMetrics`.
enum BrowserSiteControlMetrics {
    static let extensionGlyphSize: CGFloat = 17
    static let extensionColumnCount = 4
    static let triggerSize = CGSize(
        width: BrowserTabTrailingControlMetrics.pointer.controlSize.height,
        height: BrowserTabTrailingControlMetrics.pointer.controlSize.height
    )
}
