import SwiftUI

/// Where a link that arrives from outside a page ends up.
struct BrowserLinkSettingsPane: View {
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController
    /// Opens a sample Peek over Settings, for a shell that can show one there.
    var testPeek: (() -> Void)? = nil

    var body: some View {
        BrowserSettingsCoreDestination(
            destination: .links, browser: browser,
            surfaces: BrowserSettingsSurfaceViews(
                testPeek: testPeek,
                linkRoutesView: BrowserLinkRoutingSettingsSection(
                    browser: browser, spaceAccess: spaceAccess, links: browser.linkPreferences
                )
            )
        )
    }
}
