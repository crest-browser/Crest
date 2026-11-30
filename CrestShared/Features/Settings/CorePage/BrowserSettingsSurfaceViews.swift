import SwiftUI

/// The native views drawn at Settings surface markers.
@MainActor
struct BrowserSettingsSurfaceViews: SettingsSurfaceVisitor {
    // MARK: - Variables

    let previewSpace: SpaceModel?
    let widgetRuntime: BrowserSidebarWidgetRuntime?

    // MARK: - Actions - Sections

    func wholeSection(_ section: SettingsSection) -> AnyView? {
        let surfaces: [SettingsSection: SettingsSurface] = [
            .defaultBrowser: .defaultBrowser,
            .translationLanguages: .translationLanguages,
            .tidy: .tabTidying,
            .sidebarWidgets: .sidebarWidgets,
        ]
        return surfaces[section]?.visit(with: self)
    }

    /// The three switches still read the platform store until it adopts into the core.
    func legacyAppearanceBinding(_ item: SettingsItem) -> Binding<Bool>? {
        let keys: [SettingsItem: ReferenceWritableKeyPath<BrowserDeviceAppearanceStore, Bool>] = [
            .showsPictureInPictureBorder: \.showsPictureInPictureBorder,
            .usesSquarePictureInPictureCorners: \.usesSquarePictureInPictureCorners,
            .allowsFloatingSidebar: \.allowsFloatingSidebar,
        ]
        return keys[item].map { key in
            let appearance = BrowserDeviceAppearanceStore.shared
            return Binding(get: { appearance[keyPath: key] }, set: { appearance[keyPath: key] = $0 })
        }
    }

    // MARK: - Actions - Surfaces

    func defaultBrowser() -> AnyView { AnyView(BrowserDefaultBrowserSection()) }

    func translationLanguages() -> AnyView { AnyView(BrowserTranslationLanguagesSettingsSection()) }

    func pictureInPicturePreview() -> AnyView {
        #if os(macOS)
            AnyView(BrowserPictureInPictureSettingsPreview(previewSpace: previewSpace))
        #else
            AnyView(EmptyView())
        #endif
    }

    func tabTidying() -> AnyView { AnyView(BrowserTidySettingsSection()) }

    func sidebarWidgets() -> AnyView {
        AnyView(widgetRuntime.map { BrowserSidebarWidgetSettingsSection(runtime: $0) })
    }

    func linkRoutes() -> AnyView { AnyView(EmptyView()) }
    func appIdentity() -> AnyView { AnyView(EmptyView()) }
    func softwareUpdates() -> AnyView { AnyView(EmptyView()) }
    func releaseNotes() -> AnyView { AnyView(EmptyView()) }
    func dataPortability() -> AnyView { AnyView(EmptyView()) }
    func paletteSections() -> AnyView { AnyView(EmptyView()) }
    func searchProviders() -> AnyView { AnyView(EmptyView()) }
    func adsAndTrackersFilterLists() -> AnyView { AnyView(EmptyView()) }
    func regionalFilterLists() -> AnyView { AnyView(EmptyView()) }
    func annoyancesFilterLists() -> AnyView { AnyView(EmptyView()) }
    func filterListUpdates() -> AnyView { AnyView(EmptyView()) }
    func customFilterLists() -> AnyView { AnyView(EmptyView()) }
    func customFilters() -> AnyView { AnyView(EmptyView()) }
    func blockingSites() -> AnyView { AnyView(EmptyView()) }
    func shortcuts() -> AnyView { AnyView(EmptyView()) }
    func engineFeatureFlags() -> AnyView { AnyView(EmptyView()) }
    func lookAndFeelPreview() -> AnyView { AnyView(EmptyView()) }
    func addressBarPlacement() -> AnyView { AnyView(EmptyView()) }
    func spaceIconDisplay() -> AnyView { AnyView(EmptyView()) }
    func appearanceAccent() -> AnyView { AnyView(EmptyView()) }
    func appIcon() -> AnyView { AnyView(EmptyView()) }
    func downloadLocation() -> AnyView { AnyView(EmptyView()) }
    func spaceLock() -> AnyView { AnyView(EmptyView()) }
    func systemPermissions() -> AnyView { AnyView(EmptyView()) }
    func chosenSpacePrivacy() -> AnyView { AnyView(EmptyView()) }
    func spaceExtensions() -> AnyView { AnyView(EmptyView()) }
    func savedSitePermissions() -> AnyView { AnyView(EmptyView()) }
    func websiteData() -> AnyView { AnyView(EmptyView()) }
    func clearBrowsingData() -> AnyView { AnyView(EmptyView()) }
}
