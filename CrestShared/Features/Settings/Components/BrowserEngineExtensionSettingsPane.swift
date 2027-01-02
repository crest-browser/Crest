import SwiftUI

/// Engines without extensions omit this destination from the core catalog.
/// Chromium supplies its own pane and excludes this file.
struct BrowserEngineExtensionSettingsPane: View {
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController
    var spaceID: UUID?

    var body: some View { EmptyView() }
}
