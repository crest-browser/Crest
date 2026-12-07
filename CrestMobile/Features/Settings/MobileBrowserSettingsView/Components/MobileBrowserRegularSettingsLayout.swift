import SwiftUI

struct MobileBrowserRegularSettingsLayout: View {
    let browser: BrowserStore
    let pages: MobileBrowserPageStore
    let spaceAccess: BrowserSpaceAccessController
    let dataDeleter: any BrowserSpaceDataDeleting
    @Binding var selection: BrowserSettingsDestination
    @Binding var searchText: String
    let search: BrowserSettingsSearch
    let openSection: (SettingsSearchTarget) -> Void
    let dismiss: (() -> Void)?

    var body: some View {
        NavigationSplitView {
            MobileBrowserSettingsDestinationList(
                selection: $selection,
                searchText: $searchText,
                state: browser.core.state,
                search: search,
                openSection: openSection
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
        }
        .navigationSplitViewStyle(.balanced)
    }
}
