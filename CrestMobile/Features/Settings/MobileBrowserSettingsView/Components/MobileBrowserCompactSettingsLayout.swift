import SwiftUI

struct MobileBrowserCompactSettingsLayout: View {
    let browser: BrowserStore
    let pages: MobileBrowserPageStore
    let spaceAccess: BrowserSpaceAccessController
    let dataDeleter: any BrowserSpaceDataDeleting
    @Binding var searchText: String
    @Binding var path: [BrowserSettingsDestination]
    let dismiss: (() -> Void)?

    @Environment(\.locale) private var locale
    @Environment(\.browserSettingsUsesLiveSidebar) private var usesLiveSidebar
    /// Where a section row pushes its page open.
    @State private var requestedTarget: BrowserSettingsTarget?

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
                        ForEach(listedTargets(of: destination)) { target in
                            Button {
                                requestedTarget = target
                                path.append(destination)
                            } label: {
                                MobileSettingsSectionResultRow(section: target.section, destination: destination)
                            }
                            // A list tints a button's label with the accent;
                            // a section row reads in the label color, as the
                            // page rows do.
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("settings-result-\(destination.name)-\(target.anchor)")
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
                .environment(\.browserSettingsTargetRequest, $requestedTarget)
                .environment(\.browserSettingsOpeningTarget, requestedTarget)
            }
        }
    }

    private var query: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The sections of `destination` a search lists under its row, once the
    /// search is long enough to mean something.
    private func listedTargets(of destination: BrowserSettingsDestination) -> [BrowserSettingsTarget] {
        guard query.count >= 2 else { return [] }
        // The Spaces page draws some sections only in one of its layouts.
        let spaces = MobileSpaceSettingsLayout.shown(usesLiveSidebar: usesLiveSidebar)
        return destination.targets(matching: query, locale: locale, in: browser).filter(spaces.draws)
    }

    private var filteredDestinations: [BrowserSettingsDestination] {
        BrowserSettingsDestination.visible(
            matching: searchText,
            locale: locale,
            in: browser.core.state
        )
    }
}
