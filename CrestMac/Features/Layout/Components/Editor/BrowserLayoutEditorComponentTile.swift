import AppKit
import SwiftUI

/// One component in the editor: a piece of it as the canvas draws one where
/// it starts down a sidebar and across a bar, each on the plate the canvas
/// lays under it, or across a bar alone for a command's button, and its
/// name under it. Dragged out, it
/// becomes a new piece where it lands; clicked, it goes where it first fits.
/// One the layout already places, and may place only once, rests dimmed with
/// a check.
struct BrowserLayoutEditorComponentTile: View {
    // MARK: - Static Variables

    /// How tall the room the picture stands in is: a bar's row, and a margin
    /// over and under it.
    static let pictureHeight: CGFloat = BrowserLayoutPlan.fieldHeight + 12
    /// How tall the room the pictures of a component standing down a
    /// sidebar and across a bar stand in is.
    static let pairHeight: CGFloat = 78
    /// The room between the picture and the name.
    static let gap: CGFloat = 5
    /// How tall the name's line stands.
    static let nameHeight: CGFloat = 16

    /// How far a placed component fades.
    private static let placedOpacity = 0.5
    /// How much of the tile the picture down a sidebar may take, and the
    /// room between it and the one across a bar.
    private static let columnShare: CGFloat = 0.42
    private static let pairGap: CGFloat = 8

    // MARK: - Variables

    let kind: LayoutPieceKind
    let isPlaced: Bool
    let session: BrowserLayoutEditorSession
    let pieces: BrowserLayoutPieceContext
    let editor: BrowserLayoutEditorContext?
    /// How wide the tile stands.
    let width: CGFloat
    /// How the component stands down a sidebar, or nil where the tile shows
    /// it across a bar alone.
    var samples: BrowserLayoutComponentSamples?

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

    /// Whether the tile shows the component down a sidebar beside it across
    /// a bar.
    private var showsPair: Bool {
        samples != nil && BrowserLayoutComponentSamples.standsInBothForms(kind)
    }

    /// The plate's shape, the canvas's.
    private var plate: RoundedRectangle {
        RoundedRectangle(cornerRadius: BrowserLayoutPlan.plateRadius, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: Self.gap) {
            picture
                .opacity(isUsedUp ? Self.placedOpacity : 1)
                // The check stands over the plate's corner, as a piece's
                // remove badge does, clear of what the picture shows.
                .overlay(alignment: .topTrailing) {
                    if isUsedUp {
                        BrowserLayoutEditorBadge(symbol: "checkmark")
                            .offset(x: BrowserLayoutEditorTray.badgeReach, y: -BrowserLayoutEditorTray.badgeReach)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: showsPair ? Self.pairHeight : Self.pictureHeight)
            Text(kind.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isUsedUp ? .secondary : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(height: Self.nameHeight)
        }
        .frame(width: width)
        .contentShape(Rectangle())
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

    /// The component on the Space's colours, down a sidebar beside across a
    /// bar or across a bar alone, each on its plate, lit as the canvas
    /// lights a piece under the pointer.
    private var picture: some View {
        Group {
            if showsPair, let samples {
                let column = CGSize(width: (width - Self.pairGap) * Self.columnShare, height: Self.pairHeight)
                HStack(spacing: Self.pairGap) {
                    plated(
                        BrowserLayoutComponentColumnSample(
                            kind: kind, size: samples.columnSize(of: kind), room: column, pieces: pieces))
                    plated(barPicture(room: width - column.width - Self.pairGap))
                }
            } else {
                plated(barPicture(room: width))
            }
        }
        // The Space's ink, as the canvas gives its pieces.
        .modifier(
            SpaceForegroundBlend(
                spaces: pieces.sidebar.availableSpaces, selectedSpaceID: pieces.model.browser.selectedSpaceID)
        )
        .modifier(
            SpacePagerColorScheme(spaces: pieces.sidebar.availableSpaces, shown: pieces.model.browser.shownSpace)
        )
        .allowsHitTesting(false)
    }

    /// The component across a bar, in `room` points.
    private func barPicture(room: CGFloat) -> some View {
        BrowserLayoutComponentRegistry(
            kind, .picture(BrowserLayoutComponentPicture(kind: kind, pieces: pieces, room: room)))
    }

    /// `content` on the plate the canvas lays under a piece.
    private func plated(_ content: some View) -> some View {
        content
            .background { plate.fill(isHovering && takesMore ? CrestColor.hover : CrestColor.chromeSurface) }
            .clipShape(plate)
    }
}

extension BrowserLayoutEditorComponentTile: @MainActor Equatable {
    /// A tile is equal to one of the same component, placed alike, as wide,
    /// in the same editor: what it draws of the Space it reads itself.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.kind == rhs.kind && lhs.isPlaced == rhs.isPlaced && lhs.session === rhs.session
            && (lhs.editor == nil) == (rhs.editor == nil) && lhs.width == rhs.width
            && (lhs.samples == nil) == (rhs.samples == nil)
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
