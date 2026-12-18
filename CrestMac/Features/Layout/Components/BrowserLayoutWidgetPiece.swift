import SwiftUI

/// Now Playing or Software Update across a bar or a side's button row, or
/// down a rail: the widget's own small form, which opens the widget's card
/// in a flyout, where a wide side shows the card itself.
///
/// Across a row, Now Playing is a field-tall capsule of the artwork, the
/// title and play or pause. Anywhere else the piece is a button's cell: the
/// update's symbol with an accent dot, or what plays. The editor draws the
/// piece with what it shows now, or with a sample while it shows nothing.
struct BrowserLayoutWidgetPiece: View {
    // MARK: - Static Variables

    /// The artwork's size in the capsule, which stands it as far in from the
    /// capsule's edges as a button stands in its cell.
    private static let artworkSize = BrowserLayoutPlan.fieldHeight - 2 * capsuleInset
    private static let capsuleInset: CGFloat = 4
    /// The card's width in its flyout: as wide as the card a sidebar of the
    /// usual width shows.
    private static let cardWidth = BrowserChromeLayout.sidebarIdealWidth - 2 * BrowserSidebarMetrics.layerInset
    private static let dotDiameter: CGFloat = 7

    // MARK: - Variables

    let kind: LayoutPieceKind
    let form: BrowserLayoutPieceForm
    /// The widget the piece shows, or nil for the editor's sample.
    let instance: BrowserSidebarWidgetInstance?
    let tabs: BrowserSidebarWidgetTabs
    let controlSize: CGSize
    /// Which edge of the piece the card's flyout points from, or nil to
    /// leave it to the window.
    var cardEdge: Edge? = nil

    @Environment(\.browserSidebarWidgetRuntime) private var runtime
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsCard = false

    private var session: BrowserMediaSessionSnapshot? {
        guard case .nowPlaying(let session) = instance?.presentation else { return nil }
        return session
    }

    private var capsuleShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: BrowserChromeLayout.addressCornerRadius, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            if form.isAcross, kind == .nowPlaying {
                capsule
            } else {
                cell
            }
        }
        // The card goes with the widget, as the deck's does.
        .onChange(of: instance == nil) { _, isGone in
            if isGone { showsCard = false }
        }
    }

    /// Now Playing across a row: what plays, which shows its tab, and play
    /// or pause.
    private var capsule: some View {
        HStack(spacing: CrestSpacing.small) {
            Button {
                if let session { tabs.activate(session.owner) }
            } label: {
                HStack(spacing: CrestSpacing.small) {
                    artwork(size: Self.artworkSize)
                    (session.map { Text($0.displayTitle) } ?? Text(kind.title))
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help(session.map { Text($0.ownerDisplayTitle) } ?? Text(kind.title))
            playback
        }
        .padding(.leading, Self.capsuleInset)
        .padding(.trailing, Self.capsuleInset / 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { CrestSurfaceLayer(shape: capsuleShape) }
        .overlay { capsuleShape.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(kind.title))
    }

    /// Play or pause, as the card offers it, or play in the editor's sample.
    @ViewBuilder private var playback: some View {
        let isPlaying = session?.playbackState == .playing && instance?.availableActions.contains(.pause) == true
        let action: BrowserSidebarWidgetAction = isPlaying ? .pause : .play
        if instance == nil || instance?.availableActions.contains(action) == true {
            Button {
                if let instance { runtime?.perform(action, on: instance.id) }
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .contentTransition(.symbolEffect(.replace))
                    .animation(CrestMotion.press.unlessReducingMotion(reduceMotion), value: isPlaying)
            }
            .buttonStyle(CrestChromeButtonStyle(controlSize: CGSize(width: Self.artworkSize, height: Self.artworkSize)))
            .accessibilityLabel(isPlaying ? "Pause" : "Play")
            .help(isPlaying ? "Pause" : "Play")
        }
    }

    /// A button's cell that opens the widget's card.
    private var cell: some View {
        Button {
            showsCard.toggle()
        } label: {
            cellFace
                .overlay(alignment: .topTrailing) {
                    if kind == .softwareUpdate {
                        Circle()
                            .fill(CrestBrandTheme.accent)
                            .frame(width: Self.dotDiameter, height: Self.dotDiameter)
                            .offset(x: Self.dotDiameter / 2, y: -Self.dotDiameter / 3)
                            .accessibilityHidden(true)
                    }
                }
        }
        .buttonStyle(CrestChromeButtonStyle(controlSize: controlSize))
        .help(Text(kind.title))
        .accessibilityLabel(Text(kind.title))
        .crestPopover(isPresented: $showsCard, arrowEdge: cardEdge) { card }
    }

    /// What plays, as its artwork, or the widget's symbol.
    @ViewBuilder private var cellFace: some View {
        if kind == .nowPlaying, session?.artworkData != nil {
            artwork(size: controlSize.height - 2 * Self.capsuleInset)
        } else {
            Image(systemName: kind.symbol)
        }
    }

    /// The card the widget shows down a wide side.
    @ViewBuilder private var card: some View {
        if let instance {
            BrowserSidebarWidgetCardContent(
                instance: instance,
                perform: { action, id in runtime?.perform(action, on: id) },
                activateMediaSession: tabs.activate,
                ownerFaviconData: tabs.faviconData
            )
            .padding(CrestSpacing.medium)
            .frame(width: Self.cardWidth)
        }
    }

    /// What plays as its artwork, or a note on a tile where it has none.
    @ViewBuilder private func artwork(size: CGFloat) -> some View {
        let shape = RoundedRectangle(
            cornerRadius: BrowserSidebarWidgetDeckStyle.artworkCornerRadius, style: .continuous)
        if let data = session?.artworkData, let image = BrowserSidebarWidgetArtwork.image(from: data) {
            image
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(shape)
                .accessibilityHidden(true)
        } else {
            CrestIconTile(systemImage: "music.note", color: CrestBrandTheme.accent, size: size, symbolSize: size * 0.45)
                .accessibilityHidden(true)
        }
    }
}
