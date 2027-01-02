import SwiftUI

struct MobileBrowserSettingsDestinationPage: View {
    let destination: BrowserSettingsDestination
    let browser: BrowserStore
    let pages: MobileBrowserPageStore
    let spaceAccess: BrowserSpaceAccessController
    let dataDeleter: any BrowserSpaceDataDeleting

    @Environment(BrowserCloudSyncController.self) private var cloudSync

    @State private var presentsPasswords = false

    var body: some View {
        BrowserSettingsDestinationRouter(
            destination: destination,
            browser: browser,
            spaceAccess: spaceAccess,
            dataDeleter: dataDeleter,
            cloudSync: cloudSync,
            permissionCenter: pages.permissionCenter,
            contentBlockingErrorDescription:
                pages.contentBlockingErrorDescription,
            passwordLayout: .mobilePage,
            managePasswords: { presentsPasswords = true }
        )
        .sheet(isPresented: $presentsPasswords) {
            MobilePasswordSettingsView(
                browser: browser,
                spaceAccess: spaceAccess
            )
        }
    }
}
