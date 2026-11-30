import SwiftUI

/// Ad blocking, which holds for every page in every Space: the level it blocks
/// at, the filter lists that level turns on, the lists the person subscribes
/// to by address, their own rules, and the sites where it blocks nothing.
/// Everything below the level waits while blocking is off.
struct BrowserAdBlockingSettingsPane: View {
    let browser: BrowserStore
    let contentBlockingErrorDescription: String?

    var body: some View {
        BrowserSettingsCoreDestination(
            destination: .adBlocking,
            browser: browser,
            nativeSections: [
                .adsAndTrackersFilterLists: { filterLists(.ads) },
                .regionalFilterLists: { filterLists(.regional) },
                .annoyancesFilterLists: { filterLists(.annoyances) },
                .filterListUpdates: {
                    AnyView(BrowserFilterListUpdateSettingsSection(core: browser.core).disabled(!blocks))
                },
                .customFilterLists: {
                    AnyView(BrowserCustomFilterListsSettingsSection(core: browser.core).disabled(!blocks))
                },
                .customFilters: {
                    AnyView(BrowserCustomFiltersSettingsSection(core: browser.core).disabled(!blocks))
                },
                .blockingSites: {
                    AnyView(BrowserBlockingSitesSettingsSection(core: browser.core).disabled(!blocks))
                },
            ],
            contentBlockingErrorDescription: blocks ? contentBlockingErrorDescription : nil
        )
    }

    private var blocks: Bool { browser.core.state.filterLists.level.blocksContent }

    private func filterLists(_ group: FilterListGroup) -> AnyView {
        AnyView(BrowserFilterListGroupSettingsSection(core: browser.core, group: group))
    }
}
