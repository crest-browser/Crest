import SwiftUI

struct MobileBrowserSettingsDestinationList: View {
    /// How wide the list's column may be beside a page on iPad.
    private static let minimumColumnWidth: CGFloat = 220
    private static let idealColumnWidth: CGFloat = 250
    private static let maximumColumnWidth: CGFloat = 290

    @Binding var selection: BrowserSettingsDestination
    @Binding var searchText: String
    /// Where a section row opens its page.
    @Binding var requestedTarget: BrowserSettingsTarget?
    /// The browser whose engines say which destinations exist, and whose
    /// Space the Spaces page edits.
    let browser: BrowserStore

    @Environment(\.locale) private var locale
    @Environment(\.browserSettingsUsesLiveSidebar) private var usesLiveSidebar

    // Rows are buttons rather than the list's own selection: a selection
    // list inside the browser's page surface never receives the tap.
    var body: some View {
        List {
            Section {
                MobileSettingsBuildHeader()
            }
            Section {
                ForEach(filteredDestinations) { destination in
                    Button {
                        // A page row opens the page as it always does; only a
                        // section row opens it at a section.
                        requestedTarget = nil
                        selection = destination
                    } label: {
                        MobileSettingsDestinationRow(destination: destination)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    // The design system's row surface marks the page that's
                    // showing, and answers the pointer and a press.
                    .buttonStyle(
                        CrestFormRowButtonStyle(isSelected: selection == destination, cornerRadius: CrestRadius.control)
                    )
                    .accessibilityIdentifier(BrowserMobileAccessibilityID.settingsDestination(destination))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .accessibilityAddTraits(selection == destination ? .isSelected : [])
                    ForEach(listedTargets(of: destination)) { target in
                        Button {
                            requestedTarget = target
                            selection = destination
                        } label: {
                            MobileSettingsSectionResultRow(section: target.section, destination: destination)
                        }
                        .buttonStyle(CrestFormRowButtonStyle(isSelected: false, cornerRadius: CrestRadius.control))
                        .accessibilityIdentifier("settings-result-\(destination.name)-\(target.anchor)")
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .listRowSpacing(CrestSpacing.extraSmall)
        .navigationSplitViewColumnWidth(
            min: Self.minimumColumnWidth, ideal: Self.idealColumnWidth, max: Self.maximumColumnWidth
        )
        .searchable(text: $searchText, prompt: "Search settings")
    }

    /// The sections of `destination` a search lists under its row, once the
    /// search is long enough to mean something.
    private func listedTargets(of destination: BrowserSettingsDestination) -> [BrowserSettingsTarget] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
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
