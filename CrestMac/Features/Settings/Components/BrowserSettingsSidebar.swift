import SwiftUI

/// The Settings pane list: a search field over the platform's own sidebar list,
/// grouped the way the macOS catalog orders it, with a row between the last
/// two groups that opens the Space manager, where the Spaces are arranged and
/// each one's settings open.
struct BrowserSettingsSidebar: View {
    @Environment(\.locale) private var locale
    @State private var hoveredItem: BrowserSettingsSidebarItem?
    @State private var isHoveringSpaces = false
    @Bindable var tabState: BrowserSettingsTabState
    let browser: BrowserStore
    /// The window Settings shows in, whose Space manager the Spaces row opens.
    let window: BrowserStore
    let openSpace: BrowserSettingsOpenSpaceAction

    private var navigation: BrowserSettingsNavigationState { tabState.navigation }
    private var state: CoreState { browser.core.state }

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
                .settingsSidebarRow(.destination(destination), hovered: $hoveredItem, selection: selection)
                .accessibilityIdentifier("settings-\(destination.name)")
            }
        }
    }

    /// The catalog's groups, keeping only the destinations the search shows.
    private var visibleGroups: [[BrowserSettingsDestination]] {
        let visible = Set(navigation.visibleDestinations(locale: locale, in: state))
        guard let catalog = state.settingsCatalog else { return [] }
        return [catalog.leading.filter(visible.contains), catalog.trailing.filter(visible.contains)]
    }

    // MARK: - Spaces

    /// The row that opens the Space manager over the window, where the
    /// Spaces are arranged and each one's settings open beside its card, as
    /// the mark at its end says. A search shows it while its name matches.
    @ViewBuilder
    private var spacesSection: some View {
        let title = String(localized: "Spaces")
        if navigation.query.isEmpty || title.localizedStandardContains(navigation.query) {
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
                .onHover { isHoveringSpaces = $0 }
                .listRowBackground(
                    Color.clear
                        .crestInteractiveSurface(isSelected: false, isHovering: isHoveringSpaces)
                        .padding(.horizontal, BrowserSettingsSidebarMetrics.rowHighlightInset)
                )
                .help("Open the Space manager")
                .accessibilityIdentifier("settings-spaces")
            }
        }
    }

    // MARK: - Selection

    /// The list's selection. A page without a row selects the row it lives
    /// under; clearing the selection is ignored, so a pane is always shown.
    private var selection: Binding<BrowserSettingsSidebarItem?> {
        Binding {
            navigation.selection.row
        } set: { item in
            item?.select(on: tabState) { id in
                openSpace(id, tab: navigation.matchingSpaceTab(locale: locale, in: state))
            }
        }
    }
}

extension View {
    /// A sidebar row for `item`, wearing Crest's hover surface while the
    /// pointer is over it unless it is the selected row.
    fileprivate func settingsSidebarRow(
        _ item: BrowserSettingsSidebarItem,
        hovered: Binding<BrowserSettingsSidebarItem?>,
        selection: Binding<BrowserSettingsSidebarItem?>
    ) -> some View {
        let isHovered = hovered.wrappedValue == item && selection.wrappedValue != item
        return
            self
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .onHover { inside in
                if inside {
                    hovered.wrappedValue = item
                } else if hovered.wrappedValue == item {
                    hovered.wrappedValue = nil
                }
            }
            .listRowBackground(
                Color.clear
                    .crestInteractiveSurface(isSelected: false, isHovering: isHovered)
                    .padding(.horizontal, BrowserSettingsSidebarMetrics.rowHighlightInset)
            )
            .tag(item)
    }
}

private enum BrowserSettingsSidebarMetrics {
    /// Matches the inset of the sidebar's own selection highlight.
    static let rowHighlightInset: CGFloat = 10
    static let spaceRowSpacing: CGFloat = 6
}
