import SwiftUI

/// A widget's compact face: a field-tall capsule of its artwork and its
/// title. The pointer over it shows the widget's controls over the title's
/// end, and a chevron to its full card; an update keeps the step it waits
/// on in view.
struct BrowserSidebarWidgetCompactFace: View {
    // MARK: - Static Variables

    /// How far the artwork stands in from the capsule's edges.
    private static let inset: CGFloat = 4
    private static let cornerRadius: CGFloat = 10
    private static var artworkSize: CGFloat { CGFloat(WidgetLook.compact.points) - 2 * inset }
    private static var controlSize: CGSize { CGSize(width: artworkSize, height: artworkSize) }

    // MARK: - Variables

    let instance: BrowserSidebarWidgetInstance
    let perform: (BrowserSidebarWidgetAction, BrowserSidebarWidgetID) -> Void
    let activateMediaSession: (BrowserTabRuntimeAssignment) -> Void
    /// Switches the deck to its full cards, or nil where the deck has one
    /// look.
    var showFull: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.browserApplicationIcon) private var applicationIcon
    @State private var isHovering = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        HStack(spacing: CrestSpacing.small) {
            identity
            controls
        }
        .padding(.leading, Self.inset)
        .padding(.trailing, Self.inset)
        .frame(maxWidth: .infinity)
        .frame(height: CGFloat(WidgetLook.compact.points))
        .background { CrestSurfaceLayer(shape: shape) }
        .overlay { shape.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
        .contentShape(shape)
        .onHover { isHovering = $0 }
        .animation(CrestMotion.press.unlessReducingMotion(reduceMotion), value: isHovering)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: instance.presentation.title))
    }

    /// The artwork and the title, which show the playing tab.
    private var identity: some View {
        Button {
            if case .nowPlaying(let session) = instance.presentation { activateMediaSession(session.owner) }
        } label: {
            HStack(spacing: CrestSpacing.small) {
                artwork
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: title)
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                    if let detail {
                        Text(verbatim: detail)
                            .font(CrestTypography.compactMetadata)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: title))
    }

    /// The widget's controls: the player's, while the pointer is over it,
    /// and an update's next step always; then the chevron to the card.
    @ViewBuilder private var controls: some View {
        switch instance.presentation {
        case .nowPlaying(let session):
            if isHovering {
                transport(session)
                    .transition(.opacity)
            }
        case .softwareUpdate:
            if let step = updateStep, let button = step.cardButton {
                Button {
                    perform(step, instance.id)
                } label: {
                    Text(button.title)
                }
                .buttonStyle(.crestPrimary)
                .controlSize(.small)
                .fixedSize()
                .accessibilityLabel(Text(button.accessibilityLabel ?? button.title))
                .help(Text(button.accessibilityLabel ?? button.title))
            }
        }
        if isHovering, let showFull {
            Button(action: showFull) {
                Image(systemName: WidgetLook.full.chevronSymbol)
            }
            .buttonStyle(CrestChromeButtonStyle(controlSize: Self.controlSize))
            .accessibilityLabel(Text(WidgetLook.full.title))
            .help(Text(WidgetLook.full.title))
            .transition(.opacity)
        }
    }

    /// Back, play or pause, and forward, where the page offers them.
    private func transport(_ session: BrowserMediaSessionSnapshot) -> some View {
        let isPlaying = session.playbackState == .playing && instance.availableActions.contains(.pause)
        let toggle: BrowserSidebarWidgetAction = isPlaying ? .pause : .play
        return HStack(spacing: 0) {
            control(.previousTrack, symbol: "backward.fill", title: "Previous")
            control(toggle, symbol: isPlaying ? "pause.fill" : "play.fill", title: isPlaying ? "Pause" : "Play")
            control(.nextTrack, symbol: "forward.fill", title: "Next")
        }
    }

    @ViewBuilder
    private func control(
        _ action: BrowserSidebarWidgetAction, symbol: String, title: LocalizedStringResource
    ) -> some View {
        if instance.availableActions.contains(action) {
            Button {
                perform(action, instance.id)
            } label: {
                Image(systemName: symbol)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(CrestChromeButtonStyle(controlSize: Self.controlSize))
            .accessibilityLabel(Text(title))
            .help(Text(title))
        }
    }

    // MARK: - Actions - Reading

    private var title: String {
        switch instance.presentation {
        case .nowPlaying(let session): session.mediaDisplayTitle
        case .softwareUpdate(let update):
            update.phase.isTitledByUpdate ? update.title : String(localized: update.phase.title)
        }
    }

    /// The playing tab's title, or nothing for an update.
    private var detail: String? {
        guard case .nowPlaying(let session) = instance.presentation else { return nil }
        return session.ownerDisplayTitle
    }

    /// The step an update waits on: its card's primary button, where it
    /// performs rather than opening a page.
    private var updateStep: BrowserSidebarWidgetAction? {
        instance.availableActions
            .filter { $0.cardButton?.isProminent == true && $0.cardButton?.opensReleasePage == false }
            .max { ($0.cardButton?.priority ?? 0) < ($1.cardButton?.priority ?? 0) }
    }

    /// The playing tab's artwork, Crest's icon for an update, or the
    /// widget's symbol on a tile.
    @ViewBuilder private var artwork: some View {
        let size = Self.artworkSize
        let shape = RoundedRectangle(
            cornerRadius: BrowserSidebarWidgetDeckStyle.artworkCornerRadius, style: .continuous)
        if case .nowPlaying(let session) = instance.presentation, let data = session.artworkData,
            let image = BrowserSidebarWidgetArtwork.image(from: data)
        {
            image
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(shape)
                .accessibilityHidden(true)
        } else if case .softwareUpdate = instance.presentation, let applicationIcon {
            applicationIcon
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else {
            CrestIconTile(
                systemImage: instance.presentation.symbol, color: CrestBrandTheme.accent, size: size,
                symbolSize: size * 0.45
            )
            .accessibilityHidden(true)
        }
    }
}
