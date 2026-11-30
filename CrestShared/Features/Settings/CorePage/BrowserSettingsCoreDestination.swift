import SwiftUI

struct BrowserSettingsCoreDestination: View {
    // MARK: - Variables

    let destination: BrowserSettingsDestination
    let browser: BrowserStore
    var previewSpace: SpaceModel?

    @Environment(\.browserSidebarWidgetRuntime) private var sidebarWidgets

    // MARK: - Actions - Drawing

    var body: some View {
        if let destination = SettingsDestination.named(destination.name) {
            BrowserSettingsCorePage(
                destination: self.destination,
                core: browser.core,
                question: SettingsPageContent(
                    destination: destination, workspaceID: browser.family.workspaceID, systemFeatures: systemFeatures
                ),
                surfaces: BrowserSettingsSurfaceViews(previewSpace: previewSpace, widgetRuntime: sidebarWidgets)
            )
        }
    }

    private var systemFeatures: [OperatingSystemFeature] {
        BrowserPageTranslation.canTranslateAutomatically ? [.automaticTranslation] : []
    }
}
