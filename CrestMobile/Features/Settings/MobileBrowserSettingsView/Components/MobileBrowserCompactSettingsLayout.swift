import SwiftUI

struct MobileBrowserCompactSettingsLayout: View {
    let browser: BrowserStore
    let pages: MobileBrowserPageStore
    let spaceAccess: BrowserSpaceAccessController
    let dataDeleter: any BrowserSpaceDataDeleting
    @Binding var searchText: String
    @Binding var path: [BrowserSettingsDestination]
    let search: BrowserSettingsSearch
    let openSection: (SettingsSearchTarget) -> Void
    let dismiss: (() -> Void)?

    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    MobileSettingsBuildHeader()
                }
                Section {
                    ForEach(filteredDestinations) { destination in
                        NavigationLink(value: destination) {
                            MobileSettingsDestinationRow(destination: destination)
                        }
                        .accessibilityIdentifier(BrowserMobileAccessibilityID.settingsDestination(destination))
                        ForEach(results.filter { $0.target.listingDestination == destination }, id: \.target) {
                            result in
                            Button {
                                openSection(result.target)
                            } label: {
                                MobileSettingsSectionResultRow(result: result, destination: destination)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier(
                                "settings-result-\(result.target.destination.name)-\(result.target.section.name)")
                        }
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbar { MobileBrowserSettingsToolbar(dismiss: dismiss) }
            .searchable(text: $searchText, prompt: "Search settings")
            .navigationDestination(for: BrowserSettingsDestination.self) {
                destination in
                MobileBrowserSettingsDestinationPage(
                    destination: destination,
                    browser: browser,
                    pages: pages,
                    spaceAccess: spaceAccess,
                    dataDeleter: dataDeleter
                )
                .navigationTitle(Text(destination.title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { MobileBrowserSettingsToolbar(dismiss: dismiss) }
            }
        }
    }

    private var filteredDestinations: [BrowserSettingsDestination] {
        BrowserSettingsDestination.visible(
            matching: searchText,
            locale: locale,
            in: browser.core.state,
            sections: results
        )
    }

    /// The sections the search finds, once it is long enough to mean
    /// something.
    private var results: [SettingsSearchEntry] {
        guard searchText.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 else { return [] }
        return search.sections(
            matching: searchText, locale: locale,
            in: BrowserSettingsSearchContext(state: browser.core.state, passwordLayout: .mobilePage))
    }
}
