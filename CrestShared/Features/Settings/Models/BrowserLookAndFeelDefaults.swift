import Foundation

/// Every value the Look and Feel pane calls "unchanged", in one place.
///
/// The pane's rows, its group resets, and its stores all read the same catalog,
/// so a default can no longer drift between the `@AppStorage` declaration that
/// seeds a control and the migration code that seeds the store.
enum BrowserLookAndFeelDefaults {
    static let appearanceMode = DeviceAppearance.default.mode
    static let spaceIcons = DeviceAppearance.default.shownSpaceIcons
    static let darkSpaceDimming = 0.0
    static let windowBorderWidth = BrowserChromeAppearance.defaultBorderWidth
    static let addressBarPlacement = DeviceAppearance.default.addressBarPlacement
    static let surfaceMaterial = DeviceAppearance.default.surfaceMaterial
    static let surfaceTone = DeviceAppearance.default.surfaceTone
    static let cornerRadius: Double = 10
    static let tabScale: Double = 1
    static let sidebarSpacing = DeviceAppearance.default.sidebarSpacing
    static let pinColumns = 0
    static let pinsFillRow = false
    static let spaceIconSizing = DeviceAppearance.default.spaceIconSizing
    static let spaceIconScale: Double = 1
    /// How long, in milliseconds, the pointer rests on the window's edge
    /// before a hidden sidebar shows.
    static let sidebarRevealDelay: Double = 200
    /// How long, in milliseconds, the sidebar slides out over the page: a
    /// third quicker than the motion it is measured against.
    static let sidebarSlideDuration: Double = 160
    /// How long a Peek takes to grow out of its link, in milliseconds.
    static let peekOpenDuration: Double = 240
    static let foldersAlwaysVisible = false
    static let foldersShowTabCounts = true
    static let previewsTabsOnHover = true
    static let previewsFoldersOnHover = true
    static let foldersShowBorders = true
    static let foldersIconOnly = false
    static let foldersTintTitle = false
    static let groupsAlwaysVisible = false
    static let groupsShowTabCounts = false
    static let groupsShowBorders = false
    static let groupsTintTitle = false
}
