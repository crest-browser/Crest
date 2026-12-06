import SwiftUI

/// Startup, browsing preferences, and the platform's default-browser actions.
struct BrowserGeneralSettingsRoute: View {
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController

    #if os(macOS)
        @Environment(\.browserSettingsTabState) private var tabState
    #endif
    var body: some View {
        form
    }

    @ViewBuilder
    private var form: some View {
        #if os(macOS)
            BrowserSettingsCoreDestination(
                destination: .general, browser: browser,
                surfaces: BrowserSettingsSurfaceViews(previewSpace: pictureInPicturePreviewSpace)
            )
        #else
            BrowserSettingsCoreDestination(destination: .general, browser: browser)
        #endif
    }

    #if os(macOS)
        private var pictureInPicturePreviewSpace: SpaceModel? {
            if let source = tabState?.pictureInPicturePreviewSpace,
                let space = browser.spaceModel(matching: source), !spaceAccess.isLocked(space)
            {
                return space
            }
            return browser.shownSpace
        }
    #endif

}
