import SwiftUI

struct MobileBrowserRegularSettingsLayout: View {
    let browser: BrowserStore
    let pages: MobileBrowserPageStore
    let spaceAccess: BrowserSpaceAccessController
    let dataDeleter: any BrowserSpaceDataDeleting
    @Binding var selection: BrowserSettingsDestination
    @Binding var searchText: String
    let dismiss: (() -> Void)?
    /// Where a section row opens its page.
    @State private var requestedTarget: BrowserSettingsTarget?

    var body: some View {
        NavigationSplitView {
            MobileBrowserSettingsDestinationList(
                selection: $selection,
                searchText: $searchText,
                requestedTarget: $requestedTarget,
                browser: browser
            )
            .navigationTitle("Settings")
        } detail: {
            MobileBrowserSettingsDestinationPage(
                destination: selection,
                browser: browser,
                pages: pages,
                spaceAccess: spaceAccess,
                dataDeleter: dataDeleter
            )
            .navigationTitle(Text(selection.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { MobileBrowserSettingsToolbar(dismiss: dismiss) }
            .environment(\.browserSettingsTargetRequest, $requestedTarget)
            .environment(\.browserSettingsOpeningTarget, requestedTarget)
        }
        .navigationSplitViewStyle(.balanced)
    }
}
