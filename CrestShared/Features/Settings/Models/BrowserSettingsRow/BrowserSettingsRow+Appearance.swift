import Foundation

/// The rows of the Appearance settings page.
///
/// The choices that change how Crest reads and behaves sit on the page; the
/// fine tuning of fills, borders and highlights waits in More Customization.
extension BrowserSettingsRow {
    // MARK: - Address bar

    #if os(macOS)
        static let addressBarPlacement = BrowserSettingsRow(
            name: "addressBarPlacement", title: "Address bar", choices: BrowserAddressBarPlacement.all.map(\.title))
    #endif

    // MARK: - Window

    static let windowBorder = BrowserSettingsRow(
        name: "windowBorder", title: "Window border", in: .moreCustomization)
    static let material = BrowserSettingsRow(
        name: "material", title: "Material", choices: CrestSurfaceMaterial.all.map(\.title), in: .moreCustomization)
    static let materialColor = BrowserSettingsRow(
        name: "materialColor", title: "Material color", choices: CrestSurfaceTone.all.map(\.title),
        in: .moreCustomization)
    static let sidebarOnRight = BrowserSettingsRow(name: "sidebarOnRight", title: "Sidebar on right")
    static let followSpaceAccent = BrowserSettingsRow(name: "followSpaceAccent", title: "Follow Space accent")
    static let appearanceMode = BrowserSettingsRow(
        name: "appearanceMode", title: "Appearance", choices: BrowserAppearanceMode.all.map(\.title))
    static let darkSpaceDimming = BrowserSettingsRow(
        name: "darkSpaceDimming", title: "Dim Space colors in dark", in: .moreCustomization)
    static let spacePageMotion = BrowserSettingsRow(
        name: "spacePageMotion", title: "Animate pages when switching Spaces")
    static let sidebarRevealWidth = BrowserSettingsRow(
        name: "sidebarRevealWidth", title: "Sidebar hover area", in: .moreCustomization)
    static let sidebarRevealDelay = BrowserSettingsRow(name: "sidebarRevealDelay", title: "Sidebar hover delay")
    static let sidebarSlideDuration = BrowserSettingsRow(name: "sidebarSlideDuration", title: "Sidebar slide time")
    static let fullScreenSidebarReveal = BrowserSettingsRow(
        name: "fullScreenSidebarReveal", title: "Show sidebar on hover in full screen")
    static let spaceShortcutSidebarReveal = BrowserSettingsRow(
        name: "spaceShortcutSidebarReveal", title: "Show sidebar when switching Spaces with shortcuts")

    // MARK: - Space icons

    /// Drawn while Space icons are icons; dots have no size.
    static let spaceIconFit = BrowserSettingsRow(
        name: "spaceIconFit", title: "Fit Space icons to sidebar", in: .moreCustomization,
        isShown: { !BrowserDeviceAppearanceStore.shared.spaceIcons.showsDots })
    static let spaceIconSize = BrowserSettingsRow(
        name: "spaceIconSize", title: "Space icon size", in: .moreCustomization,
        isShown: { !BrowserDeviceAppearanceStore.shared.spaceIcons.showsDots })

    // MARK: - Page

    static let defaultPageZoom = BrowserSettingsRow(name: "defaultPageZoom", title: "Default page zoom")

    // MARK: - Tabs and pins

    static let cornerRadius = BrowserSettingsRow(name: "cornerRadius", title: "Corner radius")
    static let tabScale = BrowserSettingsRow(name: "tabScale", title: "Tab size")
    /// The room the sidebar keeps between its rows, bars and sections.
    static let sidebarSpacing = BrowserSettingsRow(
        name: "sidebarSpacing", title: "Spacing", choices: BrowserSidebarSpacing.all.map(\.title))
    static let pinLayout = BrowserSettingsRow(name: "pinLayout", title: "Pin layout")
    static let pinsFillRow = BrowserSettingsRow(
        name: "pinsFillRow", title: "Stretch pins to fill the row", in: .moreCustomization)
    static let colorBorders = BrowserSettingsRow(name: "colorBorders", title: "Color borders", in: .moreCustomization)
    static let selectedTabOutline = BrowserSettingsRow(
        name: "selectedTabOutline", title: "Accent outline on selected tabs", in: .moreCustomization)
    /// Drawing the selected tab on white paper or on the material.
    static let selectedTabStyle = BrowserSettingsRow(
        name: "selectedTabStyle", title: "Selected tab", choices: BrowserSelectedTabStyle.all.map(\.title),
        in: .moreCustomization)
    static let selectedTabOpacity = BrowserSettingsRow(
        name: "selectedTabOpacity", title: "Selected tab opacity", in: .moreCustomization)
    static let selectedPinTint = BrowserSettingsRow(
        name: "selectedPinTint", title: "Tint selected pins", in: .moreCustomization)
    static let websitePinColors = BrowserSettingsRow(name: "websitePinColors", title: "Website colors for pins")
    static let dimUnloadedTabs = BrowserSettingsRow(name: "dimUnloadedTabs", title: "Dim unloaded tabs")
    static let pinnedFill = BrowserSettingsRow(name: "pinnedFill", title: "Pinned fill", in: .moreCustomization)
    static let selectedTabGlow = BrowserSettingsRow(
        name: "selectedTabGlow", title: "Selected tab glow", in: .moreCustomization)
    static let hoverTint = BrowserSettingsRow(name: "hoverTint", title: "Hover tint", in: .moreCustomization)

    // MARK: - Tab status

    static let tabStatus = BrowserSettingsRow(name: "tabStatus", title: "Status")
    static let audioVisualizer = BrowserSettingsRow(
        name: "audioVisualizer", title: "Audio visualizer", in: .moreCustomization)

    // MARK: - Address field

    static let addressFill = BrowserSettingsRow(name: "addressFill", title: "Color fill", in: .moreCustomization)
    static let addressBorder = BrowserSettingsRow(name: "addressBorder", title: "Border", in: .moreCustomization)
    static let addressDisplay = BrowserSettingsRow(name: "addressDisplay", title: "Address")
    static let addressEditingOutline = BrowserSettingsRow(
        name: "addressEditingOutline", title: "Accent outline while editing", in: .moreCustomization)
    static let commandPaletteMotion = BrowserSettingsRow(
        name: "commandPaletteMotion", title: "Animate into command palette", in: .moreCustomization)
    static let commandPaletteAccent = BrowserSettingsRow(
        name: "commandPaletteAccent", title: "Space accent in command palette")
    static let copyURLButton = BrowserSettingsRow(name: "copyURLButton", title: "Copy URL button")
    static let superCopy = BrowserSettingsRow(name: "superCopy", title: "Super Copy")

    // MARK: - Folders

    static let folderIconOnly = BrowserSettingsRow(name: "folderIconOnly", title: "Icon Only Folders")
    static let folderTintTitle = BrowserSettingsRow(
        name: "folderTintTitle", title: "Tint Folder Title", in: .moreCustomization)
    static let folderHighlights = BrowserSettingsRow(
        name: "folderHighlights", title: "Always show folder highlights", in: .moreCustomization)
    static let folderTabCounts = BrowserSettingsRow(name: "folderTabCounts", title: "Show folder tab counts")
    static let folderBorders = BrowserSettingsRow(
        name: "folderBorders", title: "Show folder color borders", in: .moreCustomization)

    // MARK: - Groups

    static let groupTintTitle = BrowserSettingsRow(
        name: "groupTintTitle", title: "Tint Group Name", in: .moreCustomization)
    static let groupHighlights = BrowserSettingsRow(
        name: "groupHighlights", title: "Always show group highlights", in: .moreCustomization)
    static let groupTabCounts = BrowserSettingsRow(name: "groupTabCounts", title: "Show group tab counts")
    static let groupBorders = BrowserSettingsRow(
        name: "groupBorders", title: "Show group color borders", in: .moreCustomization)

    // MARK: - Previews

    static let tabHoverPreview = BrowserSettingsRow(name: "tabHoverPreview", title: "Tabs")
    static let folderHoverPreview = BrowserSettingsRow(name: "folderHoverPreview", title: "Folders")

    // MARK: - App icon

    /// The icons to choose from: Crest's own, each house's that has one, and
    /// on the Mac one in colors of the person's own.
    static let appIconChoice = BrowserSettingsRow(
        name: "appIconChoice", title: "App icon", choices: appIconTitles)
    #if os(macOS)
        static let appIconColors = BrowserSettingsRow(name: "appIconColors", title: "Colors")
        static let appIconAppearance = BrowserSettingsRow(
            name: "appIconAppearance", title: "Appearance", choices: BrowserAppearanceMode.all.map(\.title))
    #endif

    private static var appIconTitles: [LocalizedStringResource] {
        let houses = SpaceHouse.all.filter { $0.appIconName != nil }.map(\.title)
        #if os(macOS)
            return ["Crest"] + houses + ["Custom"]
        #else
            return ["Crest"] + houses
        #endif
    }

    // MARK: - Reset

    static let resetAllAppearance = BrowserSettingsRow(name: "resetAllAppearance", title: "Reset All…")
}
