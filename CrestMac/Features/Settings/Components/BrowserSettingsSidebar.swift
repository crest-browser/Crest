import SwiftUI

/// The Settings pane list: a search field over the platform's own sidebar list,
/// grouped the way the macOS catalog orders it, with rows between the last two
/// groups that open something over the window: the Space manager, where the
/// Spaces are arranged and each one's settings open, and the layout editor,
/// where the window's chrome is arranged.
struct BrowserSettingsSidebar: View {
    @Environment(\.locale) private var locale
    /// The commands of the window Settings shows in, which open its layout
    /// editor.
    @Environment(\.browserWindowCommands) private var windowCommands
    @Bindable var tabState: BrowserSettingsTabState
    let browser: BrowserStore
    /// The window Settings shows in, whose Space manager the Spaces row opens.
    let window: BrowserStore
    let openSpace: BrowserSettingsOpenSpaceAction

    private var navigation: BrowserSettingsNavigationState { tabState.navigation }
    private var state: CoreState { browser.core.state }
    private var selectedRow: BrowserSettingsSidebarItem {
        guard case .destination(let page) = navigation.selection,
            let path = state.settingsCatalog?.path(to: page)
        else { return navigation.selection }
        return .destination(path.sidebar)
    }

    var body: some View {
        VStack(spacing: 0) {
            BrowserSettingsBuildHeader()
            searchField
            ScrollViewReader { reader in
                let groups = visibleGroups
                let commands = windowRows
                let picked = selectedRow
                List(selection: selection) {
                    if commands.isEmpty, groups.allSatisfy(\.isEmpty) {
                        Text("No matches").foregroundStyle(.secondary)
                    }
                    if let first = groups.first {
                        destinationSection(first, picked: picked)
                    }
                    overWindowSection(commands)
                    ForEach(Array(groups.dropFirst().enumerated()), id: \.offset) { _, group in
                        destinationSection(group, picked: picked)
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .browserNativeScrollState(tabState.sidebarScroll)
                // A page may be picked from elsewhere, such as the command
                // palette, and a search gives the picked row back as it ends.
                // Each letter typed goes back to the first results.
                .onAppear { followSearch(reader) }
                .onChange(of: selectedRow) { revealSelection(reader) }
                .onChange(of: navigation.query) { followSearch(reader) }
            }
        }
        .background(CrestBrandTheme.canvas)
    }

    private var searchField: some View {
        CrestSearchField("Search settings", text: $tabState.navigation.searchText)
            .padding(.horizontal, 10)
            .padding(.top, 12)
            .padding(.bottom, 4)
    }

    // MARK: - Destinations

    private func destinationSection(_ group: [BrowserSettingsDestination], picked: BrowserSettingsSidebarItem)
        -> some View
    {
        Section {
            ForEach(group) { destination in
                Label {
                    Text(destination.navigationTitle)
                } icon: {
                    BrowserSettingsSidebarGlyph(destination: destination)
                }
                .settingsSidebarRow(
                    .destination(destination),
                    isSelected: picked == .destination(destination)
                )
                .accessibilityIdentifier("settings-\(destination.name)")
                .onHover { over in
                    if destination.usesDesktopFormOnMac, case .destination(let current) = picked,
                        !current.usesDesktopFormOnMac
                    {
                        tabState.preparation.hover(over)
                    }
                }
            }
        }
    }

    /// The catalog's groups, keeping only the destinations the search shows.
    private var visibleGroups: [[BrowserSettingsDestination]] {
        BrowserSettingsDestination.groups(matching: navigation.searchText, locale: locale, in: state)
    }

    // MARK: - Over the Window

    private var windowRows: [SettingsWindowRow] {
        guard let rows = state.settingsCatalog?.overWindow else { return [] }
        return rows.filter { row in
            guard row.command == .showSpaces || windowCommands?.actions.canPerform(row.command) == true else {
                return false
            }
            return matches(row.title) || row.destination?.matchesSearchQuery(navigation.query, locale: locale) == true
                || matches(String(localized: row.command.title))
                || row.command.searchTerms.map { matches(String(localized: $0)) } == true
        }
    }

    @ViewBuilder
    private func overWindowSection(_ rows: [SettingsWindowRow]) -> some View {
        if !rows.isEmpty {
            Section {
                ForEach(rows, id: \.identifier) { row in
                    SettingsSidebarOverWindowRow(row: row) {
                        // The settings store can differ from the presenting window in a temporary session.
                        if row.command == .showSpaces {
                            window.presentSpaceManager(true)
                        } else {
                            windowCommands?.actions.perform(row.command)
                        }
                    }
                }
            }
        }
    }

    /// Whether `title` shows under the search: always while it is empty.
    private func matches(_ title: String) -> Bool {
        navigation.query.isEmpty || title.localizedStandardContains(navigation.query)
    }

    /// The first row the search leaves in the list, nil where it finds none.
    private var firstResult: String? {
        let groups = visibleGroups
        if let first = groups.first?.first { return first.id }
        if let first = windowRows.first { return first.identifier }
        return groups.dropFirst().joined().first?.id
    }

    // MARK: - Selection

    /// The list's selection. A page without a row selects the row it lives
    /// under; clearing the selection is ignored, so a pane is always shown.
    private var selection: Binding<BrowserSettingsSidebarItem?> {
        Binding {
            selectedRow
        } set: { item in
            item?.select(on: tabState) { id in
                openSpace(id, tab: navigation.matchingSpaceTab(locale: locale, in: state))
            }
        }
    }

    /// Shows the first results of a search, or the picked row without one.
    private func followSearch(_ reader: ScrollViewProxy) {
        guard !navigation.query.isEmpty else { return revealSelection(reader) }
        // The first row can't stand at the list's foot, so the list stops at
        // its very top, the room over that row included.
        if let firstResult { reader.scrollTo(firstResult, anchor: .bottom) }
    }

    /// Scrolls the list as far as it takes to show the picked row, if the
    /// list has it.
    private func revealSelection(_ reader: ScrollViewProxy) {
        guard case .destination(let destination) = selectedRow else { return }
        reader.scrollTo(destination.id)
    }
}

/// A row that opens something over the window rather than a pane: its
/// symbol in the tint, its title, and a mark at its end that says it leaves
/// Settings.
private struct SettingsSidebarOverWindowRow: View {
    // MARK: - Variables

    let row: SettingsWindowRow
    let action: () -> Void

    // MARK: - Actions - Presentation

    var body: some View {
        Button(action: action) {
            HStack(spacing: BrowserSettingsSidebarMetrics.overWindowRowSpacing) {
                Label {
                    Text(row.title)
                } icon: {
                    Image(systemName: row.symbol)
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
        .modifier(SettingsSidebarOverWindowHoverModifier())
        .commandHelp(row.command, titled: row.help)
        .accessibilityIdentifier(row.identifier)
        .id(row.identifier)
    }
}

private struct SettingsSidebarOverWindowHoverModifier: ViewModifier {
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
    /// The room between a row that opens something over the window and the
    /// mark at its end.
    static let overWindowRowSpacing: CGFloat = 6
}
