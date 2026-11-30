import SwiftUI

struct BrowserSettingsCoreDestination: View {
    // MARK: - Variables

    let destination: BrowserSettingsDestination
    let browser: BrowserStore
    var previewSpace: SpaceModel?
    var searchProviders: (() -> AnyView)? = nil
    var searchProviderLabel: ((Int) -> AnyView?)? = nil
    var nativeSections: [SettingsSurface: () -> AnyView] = [:]
    var openDestination: (SettingsDestination) -> Void = { _ in }
    var openSpace: ((UUID, SettingsSpaceTab) -> Void)? = nil
    var contentBlockingErrorDescription: String? = nil
    var linkLabel: ((SettingsItem, String) -> AnyView?)? = nil
    var actionLabel: ((SettingsItem, String) -> AnyView?)? = nil
    var wrapsForm = true

    @Environment(\.browserSidebarWidgetRuntime) private var sidebarWidgets

    // MARK: - Actions - Drawing

    var body: some View {
        BrowserSettingsCorePage(
            destination: destination,
            core: browser.core,
            question: SettingsPageContent(
                destination: destination, workspaceID: browser.family.workspaceID, systemFeatures: systemFeatures,
                windowID: browser.windowID
            ),
            surfaces: BrowserSettingsSurfaceViews(
                previewSpace: previewSpace, widgetRuntime: sidebarWidgets,
                searchProvidersView: searchProviders, searchProviderLabel: searchProviderLabel,
                nativeSections: nativeSections, browser: browser,
                contentBlockingErrorDescription: contentBlockingErrorDescription,
                linkLabel: linkLabel,
                actionLabel: actionLabel
            ),
            openDestination: openDestination,
            openSpace: openSpace,
            wrapsForm: wrapsForm
        )
    }

    private var systemFeatures: [OperatingSystemFeature] {
        BrowserPageTranslation.canTranslateAutomatically ? [.automaticTranslation] : []
    }
}
