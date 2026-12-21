import SwiftUI

/// Every Space, to switch to in one click: their crests in a well across a
/// bar or a row, and down a rail one above the other.
struct BrowserLayoutSpaceSwitcherRenderer: BrowserLayoutComponentRenderer {
    // MARK: - Static Variables

    static let traySection: BrowserLayoutTraySection? = .spaces

    /// The most Spaces a rail's Space switcher shows before it scrolls, the
    /// room between them, and how far its ends fade while it does.
    static let railSpacesShown = 6
    private static let railSpacing: CGFloat = 4
    private static let railFade: CGFloat = 16

    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
    /// to `railSpacesShown` of them, the rest a scroll away with the ends
    /// fading, the shown Space kept in view. One plate travels from the Space
    /// that was shown to the new one, straight there however far.
    private var spaceColumn: some View {
        let spaces = context.sidebar.availableSpaces
        let size = metrics.controlSize
        let pitch = size.height + Self.railSpacing
        let shown = CGFloat(min(spaces.count, Self.railSpacesShown))
        let selected = spaces.firstIndex { $0.id == model.browser.selectedSpaceID }
        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: Self.railSpacing) {
                    ForEach(spaces) { space in
                        Button {
                            context.sidebar.selectSpace(space.id)
                        } label: {
                            BrowserSpaceIdentityLabel(space: space, iconSize: 18)
                                .labelStyle(.iconOnly)
                        }
                        .buttonStyle(CrestChromeButtonStyle(controlSize: size))
                        .help(Text(verbatim: space.settings.name))
                        .id(space.id)
                    }
                }
                .background(alignment: .top) {
                    if let selected {
                        Color.clear
                            .frame(width: size.width, height: size.height)
                            .crestHoverSurface(isSelected: true)
                            .offset(y: CGFloat(selected) * pitch)
                            .animation(CrestMotion.selectionGlide.unlessReducingMotion(reduceMotion), value: selected)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: max(0, shown * pitch - Self.railSpacing))
            .mask {
                if spaces.count > Self.railSpacesShown {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .black, location: Self.railFade / max(1, shown * pitch)),
                            .init(color: .black, location: 1 - Self.railFade / max(1, shown * pitch)),
                            .init(color: .clear, location: 1),
                        ], startPoint: .top, endPoint: .bottom)
                } else {
                    Color.black
                }
            }
            .onAppear { proxy.scrollTo(model.browser.selectedSpaceID) }
            .onChange(of: model.browser.selectedSpaceID) { _, selected in
                withAnimation(CrestMotion.navigation.unlessReducingMotion(reduceMotion)) {
                    proxy.scrollTo(selected)
                }
            }
        }
    }

    private var spaceStrip: some View {
        BrowserLayoutSpaceWell(
            browser: model.browser, metrics: context.sidebar.capabilities.spacePickerMetrics,
            selectSpace: context.sidebar.selectSpace, rows: slot.form == .column ? Int(slot.piece.units) : 1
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
