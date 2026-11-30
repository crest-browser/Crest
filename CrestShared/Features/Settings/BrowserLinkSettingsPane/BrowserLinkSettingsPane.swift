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
            nativeSections: [
                .linkRoutes: {
                    AnyView(
                        BrowserLinkRoutingSettingsSection(
                            browser: browser, spaceAccess: spaceAccess, links: browser.linkPreferences
                        )
                    )
                }
            ],
            actionLabel: testPeekLabel
        )
    }

    private func testPeekLabel(_ item: SettingsItem, title: String) -> AnyView? {
        guard item == .testPeek else { return nil }
        guard let testPeek else { return AnyView(EmptyView()) }
        return AnyView(
            Button(title, systemImage: "rectangle.on.rectangle", action: testPeek)
                .buttonStyle(.bordered)
        )
    }
}
