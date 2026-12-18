import AppKit
import SwiftUI

/// One component in the editor's tray: a live picture of it on the Space's
/// colours, as it looks across a bar, and its name. Dragged out, it becomes
/// a new piece where it lands; clicked, it goes where it first fits. One the
/// layout already places, and may place only once, rests dimmed with a
/// check.
struct BrowserLayoutEditorComponentTile: View {
    // MARK: - Static Variables

    /// How tall the well the picture lies in stands.
    static let wellHeight: CGFloat = 56
    /// The room round the well and the name, inside the tile.
    static let inset: CGFloat = CrestSpacing.small
    /// The room between the well and the name.
    static let gap: CGFloat = 6
    /// How tall the name's line stands.
    static let nameHeight: CGFloat = 16
    /// How tall a tile stands.
    static var height: CGFloat { inset + wellHeight + gap + nameHeight + inset }

    /// The width a wide component is drawn at before it is scaled into the
    /// well.
    private static let pictureWidth: CGFloat = 210
    /// How far a wide component is scaled down into the well.
    private static let pictureScale: CGFloat = 0.56
    /// The width the address field is drawn at, and how far it is scaled,
    /// which keeps its words legible in the well.
    private static let fieldWidth: CGFloat = 168
    private static let fieldScale: CGFloat = 0.8
    /// How far a placed component fades.
    private static let placedOpacity = 0.5

    // MARK: - Variables

    let kind: LayoutPieceKind
    let isPlaced: Bool
    let session: BrowserLayoutEditorSession
    let pieces: BrowserLayoutPieceContext
    let editor: BrowserLayoutEditorContext?

    @State private var isHovering = false

    /// Whether the tile gives another piece: while the layout takes
    /// changes, any component a layout may hold many of, or one it doesn't
    /// hold yet.
    private var takesMore: Bool {
        editor != nil && (kind.allowsMany || !isPlaced)
    }

    /// Whether the layout already holds the one piece of the component it
    /// may.
    private var isUsedUp: Bool { isPlaced && !kind.allowsMany }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: Self.gap) {
            picture
            Text(kind.title)
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(height: Self.nameHeight)
        }
        .padding(Self.inset)
        .frame(maxWidth: .infinity)
        .background { shape.fill(isHovering && takesMore ? CrestColor.hover : CrestColor.chromeSurface) }
        .overlay { shape.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
        .opacity(isUsedUp ? Self.placedOpacity : 1)
        // The check stands over the tile's corner, as a piece's remove
        // badge does, clear of what the picture shows.
        .overlay(alignment: .topTrailing) {
            if isUsedUp {
                BrowserLayoutEditorBadge(symbol: "checkmark")
                    .offset(x: BrowserLayoutEditorTray.badgeReach, y: -BrowserLayoutEditorTray.badgeReach)
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            BrowserLayoutEditorTileGrip(
                kind: kind, takesMore: takesMore, session: session, editor: editor,
                hoverChanged: { isHovering = $0 })
        }
        .animation(CrestMotion.hover, value: isHovering)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(kind.title))
        .accessibilityValue(isPlaced ? Text("In the layout") : Text(""))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if takesMore { session.add(kind) } }
    }

    /// The component on the Space's colours: a button as its glyph, at the
    /// size it draws in a bar, and anything wider as it draws across a bar,
    /// scaled into the well.
    private var picture: some View {
        Group {
            if kind.controlUnits != nil {
                Image(systemName: kind.symbol)
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 28, height: 28)
            } else if kind == .flexibleSpace {
                BrowserLayoutPiecePlaceholder(kind: kind, form: .bar)
                    .frame(width: 60, height: 24)
            } else if kind == .addressField {
                BrowserLayoutFieldStandIn(kind: kind, form: .bar)
                    .frame(width: Self.fieldWidth, height: BrowserLayoutPlan.fieldHeight)
                    .scaleEffect(Self.fieldScale)
                    .frame(
                        width: Self.fieldWidth * Self.fieldScale,
                        height: BrowserLayoutPlan.fieldHeight * Self.fieldScale)
            } else if kind == .siteControls {
                BrowserLayoutFieldStandIn(kind: kind, form: .bar)
            } else if kind.isConditional {
                widgetRow
            } else if kind == .pinnedExtensions {
                extensions
            } else {
                BrowserLayoutPieceView(piece: sample, form: .bar, context: pieces.lifted)
                    .environment(\.browserLayoutIsPicture, true)
                    .frame(width: Self.pictureWidth, height: BrowserLayoutPlan.fieldHeight)
                    .scaleEffect(Self.pictureScale)
                    .frame(
                        width: Self.pictureWidth * Self.pictureScale,
                        height: BrowserLayoutPlan.fieldHeight * Self.pictureScale)
            }
        }
        // A picture wider than a narrow tile is cut at the well's edge,
        // rather than widening the tile.
        .frame(minWidth: 0, maxWidth: .infinity)
        .frame(height: Self.wellHeight)
        .background { BrowserWindowAtmosphere(space: pieces.model.browser.shownSpace) }
        // The Space's ink, as the canvas gives its pieces, in place of the
        // tray's own labels.
        .modifier(
            SpaceForegroundBlend(
                spaces: pieces.sidebar.availableSpaces, selectedSpaceID: pieces.model.browser.selectedSpaceID)
        )
        .modifier(
            SpacePagerColorScheme(spaces: pieces.sidebar.availableSpaces, shown: pieces.model.browser.shownSpace)
        )
        .clipShape(RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous))
        .allowsHitTesting(false)
    }

    /// A widget as its row of the sidebar's widget card: its symbol on a
    /// tile and its name, at the size the card draws them.
    private var widgetRow: some View {
        HStack(spacing: CrestSpacing.small) {
            CrestIconTile(systemImage: kind.symbol, color: CrestBrandTheme.accent, size: 24, symbolSize: 12)
            Text(kind.title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, CrestSpacing.small)
    }

    /// The extensions the person pinned in the shown Space, as the bar
    /// draws them, after their symbol, which stands alone where none are
    /// pinned or the engine runs none.
    private var extensions: some View {
        HStack(spacing: CrestSpacing.extraSmall) {
            Image(systemName: kind.symbol)
                .font(.system(size: 14, weight: .medium))
                .frame(width: 28, height: 28)
            if let space = pieces.model.browser.shownSpace {
                BrowserEngineToolbarAccessory(page: nil, space: space, browser: pieces.model.browser) { false }
                    .fixedSize()
            }
        }
        .padding(.horizontal, CrestSpacing.small)
    }

    /// The component at the size it starts at across a bar.
    private var sample: LayoutPiece {
        let span = kind.bar ?? kind.side
        return LayoutPiece(id: UUID(uuid: UUID_NULL), kind: kind, units: span?.standard ?? 1, grows: false)
    }
}

extension BrowserLayoutEditorComponentTile: @MainActor Equatable {
    /// A tile is equal to one of the same component, placed alike, in the
    /// same editor: what it draws of the Space it reads itself.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.kind == rhs.kind && lhs.isPlaced == rhs.isPlaced && lhs.session === rhs.session
            && (lhs.editor == nil) == (rhs.editor == nil)
    }
}

/// The pointer over a component's tile, taken in AppKit, as the canvas takes
/// it over a piece: a press that moves picks a new piece of the component
/// up into the editor, where the session follows it to the release, and a
/// click adds one where it first fits.
private struct BrowserLayoutEditorTileGrip: NSViewRepresentable {
    // MARK: - Types

    final class Grip: NSView {
        // MARK: - Variables

        var kind: LayoutPieceKind?
        var takesMore = false
        var session: BrowserLayoutEditorSession?
        var editor: BrowserLayoutEditorContext?
        var hoverChanged: ((Bool) -> Void)?
        /// Where the press began, in the window, until it moves far enough
        /// to pick a piece up or is let go.
        private var press: CGPoint?
        private lazy var tracking = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)

        // MARK: - Initializers

        override init(frame: NSRect) {
            super.init(frame: frame)
            addTrackingArea(tracking)
            setAccessibilityElement(false)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        // MARK: - Actions - Input

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseEntered(with event: NSEvent) {
            hoverChanged?(true)
        }

        override func mouseExited(with event: NSEvent) {
            hoverChanged?(false)
        }

        override func mouseDown(with event: NSEvent) {
            press = takesMore ? event.locationInWindow : nil
        }

        override func mouseDragged(with event: NSEvent) {
            guard let press, let kind, let session, let editor, let window,
                hypot(event.locationInWindow.x - press.x, event.locationInWindow.y - press.y)
                    >= BrowserLayoutEditorTileGrip.liftDistance,
                let start = session.point(press, in: window),
                let location = session.point(event.locationInWindow, in: window)
            else { return }
            self.press = nil
            hoverChanged?(false)
            // Once lifted, the session follows the pointer to the release.
            editor.lift(kind.unsized(id: UUID()), at: location, pressedAt: start)
            editor.move(to: location)
        }

        override func mouseUp(with event: NSEvent) {
            defer { press = nil }
            guard press != nil, let kind, let session else { return }
            session.add(kind)
        }
    }

    // MARK: - Static Variables

    /// How far a press moves before it picks a piece up.
    static let liftDistance: CGFloat = 3

    // MARK: - Variables

    let kind: LayoutPieceKind
    let takesMore: Bool
    let session: BrowserLayoutEditorSession
    let editor: BrowserLayoutEditorContext?
    let hoverChanged: (Bool) -> Void

    // MARK: - Actions - Hosting

    func makeNSView(context: Context) -> Grip {
        Grip()
    }

    func updateNSView(_ grip: Grip, context: Context) {
        grip.kind = kind
        grip.takesMore = takesMore
        grip.session = session
        grip.editor = editor
        grip.hoverChanged = hoverChanged
        grip.toolTip = String(localized: kind.title)
    }
}
