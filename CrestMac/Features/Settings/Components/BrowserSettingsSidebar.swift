import SwiftUI

/// The Settings pane list: a search field over the platform's own sidebar list,
/// grouped the way the macOS catalog orders it, with a row between the last
/// two groups that opens the Space manager, where the Spaces are arranged and
/// each one's settings open. A search lists the sections it finds under the
/// page each is on, and those of the shown Space's page under the Spaces row.
struct BrowserSettingsSidebar: View {
    @Environment(\.locale) private var locale
    @State private var search: BrowserSettingsSearch
    @Bindable var tabState: BrowserSettingsTabState
    let browser: BrowserStore
    /// The window Settings shows in, whose Space manager the Spaces row opens.
    let window: BrowserStore
    let spaceAccess: BrowserSpaceAccessController
    let openSpace: BrowserSettingsOpenSpaceAction

    private var navigation: BrowserSettingsNavigationState { tabState.navigation }
    private var state: CoreState { browser.core.state }

    init(
        tabState: BrowserSettingsTabState, browser: BrowserStore, window: BrowserStore,
        spaceAccess: BrowserSpaceAccessController, openSpace: BrowserSettingsOpenSpaceAction
    ) {
        self.tabState = tabState
        self.browser = browser
        self.window = window
        self.spaceAccess = spaceAccess
        self.openSpace = openSpace
        _search = State(initialValue: BrowserSettingsSearch(core: browser.core))
    }

    var body: some View {
        VStack(spacing: 0) {
            BrowserSettingsBuildHeader()
            searchField
            List(selection: selection) {
                if let first = visibleGroups.first {
                    destinationSection(first)
                }
                spacesSection
                ForEach(Array(visibleGroups.dropFirst().enumerated()), id: \.offset) { _, group in
                    destinationSection(group)
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .browserNativeScrollState(tabState.sidebarScroll)
        }
        .background(CrestBrandTheme.canvas)
        .task(id: searchQuestion) { search.ask(searchQuestion) }
    }

    private var searchField: some View {
        CrestSearchField("Search settings", text: $tabState.navigation.searchText)
            .padding(.horizontal, 10)
            .padding(.top, 12)
            .padding(.bottom, 4)
    }

    // MARK: - Destinations

    private func destinationSection(_ group: [BrowserSettingsDestination]) -> some View {
        Section {
            ForEach(group) { destination in
                Label {
                    Text(destination.navigationTitle)
                } icon: {
                    BrowserSettingsSidebarGlyph(destination: destination)
                }
                .settingsSidebarRow(
                    .destination(destination),
                    isSelected: selection.wrappedValue == .destination(destination)
                )
                .accessibilityIdentifier("settings-\(destination.name)")
                ForEach(results(under: destination), id: \.target) { result in
                    resultRow(result, on: Text(destination.navigationTitle))
                        .settingsSidebarRow(
                            .section(result.target), isSelected: selection.wrappedValue == .section(result.target)
                        )
                        .simultaneousGesture(
                            TapGesture().onEnded {
                                BrowserSettingsSidebarItem.section(result.target).reselect(on: tabState)
                            }
                        )
                        .accessibilityIdentifier(
                            "settings-result-\(result.target.destination.name)-\(result.target.section.name)")
                }
            }
        }
    }

    /// The catalog's groups, keeping only the destinations the search shows.
    private var visibleGroups: [[BrowserSettingsDestination]] {
        let visible = Set(navigation.visibleDestinations(locale: locale, in: state, sections: foundSections))
        guard let catalog = state.settingsCatalog else { return [] }
        return [catalog.leading.filter(visible.contains), catalog.trailing.filter(visible.contains)]
    }

    // MARK: - Search results

    /// The sections of every page and of the shown Space's page that the
    /// search finds, once it is long enough to mean something.
    private var foundSections: [SettingsSearchEntry] {
        guard navigation.query.count >= Self.minimumSectionQueryLength else { return [] }
        return search.sections(matching: navigation.query, locale: locale, in: searchContext)
    }

    /// The sections found on pages listed under `destination`'s row: its own
    /// page's, and those of pages that open from it.
    private func results(under destination: BrowserSettingsDestination) -> [SettingsSearchEntry] {
        foundSections.filter { $0.target.listingDestination == destination }
    }

    /// The sections found on the shown Space's page.
    private var spaceResults: [SettingsSearchEntry] {
        foundSections.filter { $0.target.spaceTab != nil }
    }

    /// A section the search found, under the row of the page it opens, which
    /// VoiceOver names with its page.
    private func resultRow(_ result: SettingsSearchEntry, on page: Text) -> some View {
        HStack(spacing: CrestSpacing.extraSmall) {
            Text(result.title)
            // A section drawn twice on one page names the part that folds.
            if result.target.destination.foldsIntoParent {
                Text(result.target.destination.navigationTitle).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .padding(.leading, BrowserSettingsSidebarMetrics.resultIndent)
        .accessibilityLabel(Text("\(Text(result.title)), \(page)"))
    }

    /// The Space whose page the Spaces row's results open: the one the
    /// window shows.
    private var shownSpace: SpaceModel? {
        window.shownSpace.flatMap { browser.spaceModel($0.id) }
    }

    private var searchQuestion: SettingsSearchIndex {
        SettingsSearchIndex(
            workspaceID: browser.family.workspaceID,
            systemFeatures: BrowserSettingsSearch.systemFeatures(browser: browser),
            spaceID: shownSpace?.id
        )
    }

    private var searchContext: BrowserSettingsSearchContext {
        BrowserSettingsSearchContext(
            state: state, passwordLayout: .macOSPage, isSpaceLocked: shownSpace.map(spaceAccess.isLocked) ?? true
        )
    }

    /// The shortest query that lists sections as well as pages.
    private static var minimumSectionQueryLength: Int { 2 }

    // MARK: - Spaces

    /// The row that opens the Space manager over the window, where the
    /// Spaces are arranged and each one's settings open beside its card, as
    /// the mark at its end says. A search shows it while its name matches.
    @ViewBuilder
    private var spacesSection: some View {
        let title = String(localized: "Spaces")
        if navigation.query.isEmpty || title.localizedStandardContains(navigation.query) || !spaceResults.isEmpty {
            Section {
                Button {
                    window.presentSpaceManager(true)
                } label: {
                    HStack(spacing: BrowserSettingsSidebarMetrics.spaceRowSpacing) {
                        Label {
                            Text(title)
                        } icon: {
                            Image(systemName: "rectangle.split.3x1.fill")
                                .fontWeight(.semibold)
                                .foregroundStyle(.tint)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "arrow.up.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .modifier(SettingsSidebarSpacesHoverModifier())
                .help("Open the Space manager")
                .accessibilityIdentifier("settings-spaces")
                if let shownSpace {
                    ForEach(spaceResults, id: \.target) { result in
                        spaceResultRow(result, of: shownSpace)
                    }
                }
            }
        }
    }

    /// A section the search found on the shown Space's page, which opens the
    /// page at that section.
    private func spaceResultRow(_ result: SettingsSearchEntry, of space: SpaceModel) -> some View {
        Button {
            guard let tab = result.target.spaceTab else { return }
            openSpace(space.id, tab: tab, intent: .reveal(result.target))
        } label: {
            resultRow(result, on: Text(space.settings.name))
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .modifier(SettingsSidebarSpacesHoverModifier())
        .accessibilityIdentifier(
            "settings-result-space-\(result.target.spaceTab?.name ?? "")-\(result.target.section.name)")
    }

    // MARK: - Selection

    /// The list's selection. A page without a row selects the row it lives
    /// under, as does a section's result the search no longer lists;
    /// clearing the selection is ignored, so a pane is always shown.
    private var selection: Binding<BrowserSettingsSidebarItem?> {
        Binding {
            let row = navigation.selection.row
            guard case .section(let target) = row, !foundSections.contains(where: { $0.target == target }) else {
                return row
            }
            return navigation.selection.page.row
        } set: { item in
            item?.select(on: tabState) { id in
                openSpace(id, tab: navigation.matchingSpaceTab(locale: locale, in: state))
            }
        }
    }
}

private struct SettingsSidebarSpacesHoverModifier: ViewModifier {
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .onHover { isHovered = $0 }
            .listRowBackground(
                Color.clear
                    .crestInteractiveSurface(isSelected: false, isHovering: isHovered)
                    .padding(.horizontal, BrowserSettingsSidebarMetrics.rowHighlightInset)
            )
    }
}

private struct SettingsSidebarRowModifier: ViewModifier {
    let item: BrowserSettingsSidebarItem
    let isSelected: Bool
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .onHover { isHovered = $0 }
            .listRowBackground(
                Color.clear
                    .crestInteractiveSurface(isSelected: false, isHovering: isHovered && !isSelected)
                    .padding(.horizontal, BrowserSettingsSidebarMetrics.rowHighlightInset)
            )
            .tag(item)
    }
}

extension View {
    /// A sidebar row for `item`, wearing Crest's hover surface while the
    /// pointer is over it unless it is the selected row.
    fileprivate func settingsSidebarRow(
        _ item: BrowserSettingsSidebarItem,
        isSelected: Bool
    ) -> some View {
        modifier(SettingsSidebarRowModifier(item: item, isSelected: isSelected))
    }
}

private enum BrowserSettingsSidebarMetrics {
    /// Matches the inset of the sidebar's own selection highlight.
    static let rowHighlightInset: CGFloat = 10
    static let spaceRowSpacing: CGFloat = 6
    /// How far a section's result sits in from the row of its page.
    static let resultIndent: CGFloat = 28
}
