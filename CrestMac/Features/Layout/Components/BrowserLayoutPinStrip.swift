import SwiftUI

/// The shown Space's pinned tabs as a row of icons across a bar, or a column
/// down a rail. A side's column shows them as the sidebar's grid does, in
/// the Space's pager.
struct BrowserLayoutPinStrip: View {
    // MARK: - Static Variables

    /// The most pins a rail shows at once.
    private static let railShows = 6

    // MARK: - Variables

    let model: BrowserRootModel
    let form: BrowserLayoutPieceForm

    // MARK: - Actions - Presentation

    var body: some View {
        if let space = model.browser.shownSpace {
            let pins = space.shownPins
            if form.isAcross {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) { tiles(pins, in: space) }
                        .frame(maxHeight: .infinity)
                }
            } else if form.isRail {
                // A rail shows a few pins and scrolls through the rest, and
                // in a short window gives way down to one, so the pieces
                // below stay on show.
                let shows = min(pins.count, Self.railShows)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 4) { tiles(pins, in: space) }
                        .frame(maxWidth: .infinity)
                }
                .frame(
                    minHeight: shows > 0 ? 32 : 0,
                    maxHeight: CGFloat(shows) * 32 + CGFloat(max(0, shows - 1)) * 4)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 40), spacing: 4)], spacing: 4) {
                    tiles(pins, in: space)
                }
                .padding(.horizontal, BrowserSidebarMetrics.layerInset)
            }
        }
    }

    @ViewBuilder private func tiles(_ pins: [TabStateModel], in space: SpaceModel) -> some View {
        ForEach(pins) { tab in
            BrowserLayoutPinTile(model: model, space: space, tab: tab)
        }
    }
}

/// One pinned tab's icon, which shows its page.
struct BrowserLayoutPinTile: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let tab: TabStateModel

    @State private var isHovering = false

    // MARK: - Actions - Presentation

    var body: some View {
        Button {
            model.browser.selectTab(tab.id)
            model.pages.select()
        } label: {
            TabStateFaviconView(
                tab: tab, favicons: model.browser.core.state.favicons, profileID: space.profileID, size: 16
            )
            .frame(width: 32, height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .crestInteractiveSurface(isSelected: isSelected, isHovering: isHovering)
        .help(Text(verbatim: tab.title))
        .accessibilityLabel(Text(verbatim: tab.title))
    }

    private var isSelected: Bool {
        model.browser.windowModel?.shownTabIDs.contains(tab.id) == true
    }
}
