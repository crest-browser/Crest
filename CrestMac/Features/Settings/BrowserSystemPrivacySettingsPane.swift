import SwiftUI

/// What macOS lets Crest reach, and the way into each Space's own privacy.
struct BrowserSystemPrivacySettingsPane: View {
    @Environment(\.browserSettingsOpenSpace) private var openSpace
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController

    var body: some View {
        BrowserSettingsCoreDestination(
            destination: .privacy, browser: browser,
            nativeSections: [
                .systemPermissions: {
                    AnyView(BrowserSystemPermissionSettingsSection(browser: browser, spaceAccess: spaceAccess))
                }
            ],
            openSpace: openSpace.map { route in { spaceID, tab in route(spaceID, tab: tab) } }
        )
    }
}

/// Opens one page of a Space's settings from anywhere inside Settings.
struct BrowserSettingsOpenSpaceAction {
    let open: @MainActor (UUID, BrowserSpaceSettingsTab?, BrowserSettingsSpaceIntent) -> Void

    /// Shows `tab` of the Space, or the page it last showed when nil.
    @MainActor
    func callAsFunction(
        _ id: UUID, tab: BrowserSpaceSettingsTab? = nil, intent: BrowserSettingsSpaceIntent = .none
    ) {
        open(id, tab, intent)
    }
}

private struct BrowserSettingsOpenSpaceKey: EnvironmentKey {
    static let defaultValue: BrowserSettingsOpenSpaceAction? = nil
}

extension EnvironmentValues {
    var browserSettingsOpenSpace: BrowserSettingsOpenSpaceAction? {
        get { self[BrowserSettingsOpenSpaceKey.self] }
        set { self[BrowserSettingsOpenSpaceKey.self] = newValue }
    }
}
