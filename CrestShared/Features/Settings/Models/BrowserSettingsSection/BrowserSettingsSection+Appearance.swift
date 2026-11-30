import Foundation

/// The sections of the Appearance settings page.
///
/// The window, tabs, address field, zoom and app icon. Each group lists its
/// rows, so a search finds every row by the title it draws, on the page or
/// in More Customization.
extension BrowserSettingsSection {
    static let addressBar = BrowserSettingsSection(
        name: "addressBar", title: "Address bar",
        searchTerms: "address bar toolbar position layout",
        rows: addressBarRows)
    static let spaceIcons = BrowserSettingsSection(
        name: "spaceIcons", title: "Space icons",
        searchTerms: "Space icons fit size sidebar automatic dots",
        rows: [.spaceIconFit, .spaceIconSize])
    static let windowAppearance = BrowserSettingsSection(
        name: "windowAppearance", title: "Window",
        searchTerms:
            "appearance look and feel theme accent color transparency sidebar left right borderless full screen fullscreen interface",
        rows: windowRows)
    static let pageZoom = BrowserSettingsSection(
        name: "pageZoom", title: "Page",
        searchTerms: "default page zoom percentage scale",
        rows: [.defaultPageZoom])
    static let tabAppearance = BrowserSettingsSection(
        name: "tabAppearance", title: "Tabs and pins",
        searchTerms: "tabs pins corner radius spacing padding density pin layout balanced rows accent",
        rows: [
            .cornerRadius, .tabScale, .sidebarSpacing, .pinLayout, .pinsFillRow, .colorBorders, .selectedTabOutline,
            .selectedTabStyle, .selectedTabOpacity, .selectedPinTint, .websitePinColors, .dimUnloadedTabs,
            .pinnedFill, .selectedTabGlow, .hoverTint,
        ])
    static let tabStatus = BrowserSettingsSection(
        name: "tabStatus", title: "Tab status",
        searchTerms: "tab status badge replace icon audio",
        rows: [.tabStatus, .audioVisualizer])
    static let addressAppearance = BrowserSettingsSection(
        name: "addressAppearance", title: "Address field",
        searchTerms: "address field two lines one line site only accent outline editing copy URL",
        rows: [
            .addressFill, .addressBorder, .addressDisplay, .addressEditingOutline, .commandPaletteMotion,
            .commandPaletteAccent, .copyURLButton, .superCopy,
        ])
    static let folderAppearance = BrowserSettingsSection(
        name: "folderAppearance", title: "Folders",
        searchTerms: "folders",
        rows: [.folderIconOnly, .folderTintTitle, .folderHighlights, .folderTabCounts, .folderBorders])
    static let groupAppearance = BrowserSettingsSection(
        name: "groupAppearance", title: "Groups",
        searchTerms: "groups",
        rows: [.groupTintTitle, .groupHighlights, .groupTabCounts, .groupBorders])
    /// The cards a sidebar row shows when the pointer rests on it, and on a
    /// touch device when a finger holds it too, which each platform names
    /// after the way it brings them up.
    static let hoverPreviews = BrowserSettingsSection(
        name: "hoverPreviews", title: hoverPreviewsTitle,
        searchTerms: "hover preview tabs folders cards",
        rows: [.tabHoverPreview, .folderHoverPreview])
    static let appIcon = BrowserSettingsSection(
        name: "appIcon", title: "App icon",
        searchTerms: "app icon Dock alternate icon",
        rows: appIconRows)
    static let moreCustomization = BrowserSettingsSection(
        name: "moreCustomization", title: "More Customization",
        searchTerms: "more customization animation motion fine tuning")
    static let resetAppearance = BrowserSettingsSection(
        name: "resetAppearance", title: "Reset",
        searchTerms: "reset appearance defaults",
        rows: [.resetAllAppearance])

    // MARK: - Platform rows

    /// The window's rows: those every platform draws, then the ones each
    /// platform's own part of the group adds.
    private static var windowRows: [BrowserSettingsRow] {
        let shared: [BrowserSettingsRow] = [
            .windowBorder, .material, .materialColor, .sidebarOnRight, .followSpaceAccent,
        ]
        #if os(macOS)
            return shared + [
                .appearanceMode, .darkSpaceDimming, .spacePageMotion, .sidebarRevealWidth, .sidebarRevealDelay,
                .sidebarSlideDuration, .fullScreenSidebarReveal, .spaceShortcutSidebarReveal,
            ]
        #else
            return shared + [.spacePageMotion]
        #endif
    }

    /// Only the Mac lets the address move; the phone and tablet keep it
    /// where their layout puts it.
    private static var addressBarRows: [BrowserSettingsRow] {
        #if os(macOS)
            [.addressBarPlacement]
        #else
            []
        #endif
    }

    private static var appIconRows: [BrowserSettingsRow] {
        #if os(macOS)
            [.appIconChoice, .appIconColors, .appIconAppearance]
        #else
            [.appIconChoice]
        #endif
    }

    private static var hoverPreviewsTitle: LocalizedStringResource {
        #if os(macOS)
            "Preview hover"
        #else
            "Previews"
        #endif
    }
}
