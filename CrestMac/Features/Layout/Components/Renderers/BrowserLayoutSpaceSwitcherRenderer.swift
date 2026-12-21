import SwiftUI

/// Every Space, to switch to in one click: their crests in a well across a
/// bar or a row, and down a rail one above the other.
struct BrowserLayoutSpaceSwitcherRenderer: BrowserLayoutComponentRenderer {
    // MARK: - Static Variables

    static let traySection: BrowserLayoutTraySection? = .spaces

    /// The most Spaces a rail's Space switcher shows before it scrolls.
    static let railSpacesShown = 6

    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    private var model: BrowserRootModel { slot.context.model }
    private var context: BrowserLayoutPieceContext { slot.context }

    private var metrics: BrowserSidebarNavigationControlMetrics {
        BrowserInteractionCapabilities().navigationControlMetrics
    }

    // MARK: - Actions - Presentation

    var body: some View {
        if slot.form.isRail {
            spaceColumn
        } else {
            spaceStrip
        }
    }

    /// A rail's Space switcher: each Space's crest, one above the other, up
    /// to `railSpacesShown` of them, the rest a scroll away, with the shown
    /// Space kept in view.
    private var spaceColumn: some View {
        let spaces = context.sidebar.availableSpaces
        let spacing: CGFloat = 4
        let shown = CGFloat(min(spaces.count, Self.railSpacesShown))
        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: spacing) {
                    ForEach(spaces) { space in
                        Button {
                            context.sidebar.selectSpace(space.id)
                        } label: {
                            BrowserSpaceIdentityLabel(space: space, iconSize: 18)
                                .labelStyle(.iconOnly)
                        }
                        .buttonStyle(
                            CrestChromeButtonStyle(
                                controlSize: metrics.controlSize,
                                isSelected: space.id == model.browser.selectedSpaceID)
                        )
                        .help(Text(verbatim: space.settings.name))
                        .id(space.id)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: max(0, shown * (metrics.controlSize.height + spacing) - spacing))
            .onAppear { proxy.scrollTo(model.browser.selectedSpaceID) }
            .onChange(of: model.browser.selectedSpaceID) { _, selected in
                withAnimation(CrestMotion.navigation) { proxy.scrollTo(selected) }
            }
        }
    }

    private var spaceStrip: some View {
        BrowserLayoutSpaceWell(
            browser: model.browser, metrics: context.sidebar.capabilities.spacePickerMetrics,
            selectSpace: context.sidebar.selectSpace
        )
        .modifier(SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: model.browser.shownSpace))
    }

    // MARK: - Actions - Outside a Piece

    /// How the switcher shows its Spaces, and whether it fits them to its
    /// well or keeps the size the person sets.
    static func settings(_ editing: BrowserLayoutPieceSettings) -> BrowserLayoutSpaceSwitcherSettings {
        BrowserLayoutSpaceSwitcherSettings(appearance: editing.appearance)
    }

    /// Every Space, switching to the one chosen.
    static func foldedItem(_ folded: BrowserLayoutFoldedPiece) -> BrowserLayoutSpacesMenu {
        BrowserLayoutSpacesMenu(folded: folded)
    }
}
