import SwiftUI

struct BrowserSettingsCoreDestination: View {
    // MARK: - Variables

    let destination: BrowserSettingsDestination
    let browser: BrowserStore
    var surfaces = BrowserSettingsSurfaceViews()
    var openDestination: (SettingsDestination) -> Void = { _ in }
    var openSpace: ((UUID, SettingsSpaceTab) -> Void)? = nil
    var wrapsForm = true

    @Environment(\.browserSidebarWidgetRuntime) private var sidebarWidgets

    // MARK: - Actions - Drawing

    var body: some View {
        var surfaces = surfaces
        surfaces.browser = browser
        surfaces.widgetRuntime = sidebarWidgets
        return BrowserSettingsCorePage(
            destination: destination,
            core: browser.core,
            question: SettingsPageContent(
                destination: destination, workspaceID: browser.family.workspaceID, systemFeatures: systemFeatures,
                windowID: browser.windowID
            ),
            surfaces: surfaces,
            openDestination: openDestination,
            openSpace: openSpace,
            wrapsForm: wrapsForm
        )
    }

    private var systemFeatures: [OperatingSystemFeature] {
        BrowserPageTranslation.canTranslateAutomatically ? [.automaticTranslation] : []
    }
}
