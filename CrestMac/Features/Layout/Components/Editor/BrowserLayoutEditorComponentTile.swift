import AppKit
import SwiftUI

/// One component in the editor: a piece of it as the canvas draws one where
/// it starts down a sidebar, or a command's button, on the plate the canvas
/// lays under it, and its name under it. Dragged out, it becomes a new piece
/// where it lands; clicked, it goes where it first fits. One the layout
/// already places, and may place only once, rests dimmed with a check.
struct BrowserLayoutEditorComponentTile: View {
    // MARK: - Static Variables

    /// How tall the room a button's picture stands in is: a bar's row, and a
    /// margin over and under it.
    static let buttonHeight: CGFloat = BrowserLayoutPlan.fieldHeight + 12
    /// How tall the room the picture of a component down a sidebar stands in
    /// is.
    private static let columnHeight: CGFloat = 96
    /// The room between the picture and the name.
    static let gap: CGFloat = 5
    /// How tall the name's line stands.
    static let nameHeight: CGFloat = 16

    /// How far a placed component fades.
    private static let placedOpacity = 0.5

    // MARK: - Variables

    let part: BrowserLayoutPart
    let isPlaced: Bool
    let session: BrowserLayoutEditorSession
    let pieces: BrowserLayoutPieceContext
    let editor: BrowserLayoutEditorContext?
    /// How wide the tile stands.
    let width: CGFloat
    /// How the component stands down a sidebar.
    let samples: BrowserLayoutComponentSamples

    @State private var isHovering = false

    /// Whether the tile gives another piece: while the layout takes
    /// changes, any component a layout may hold many of, or one it doesn't
    /// hold yet.
    private var takesMore: Bool {
        editor != nil && (!part.standsOnce || !isPlaced)
    }

    /// Whether the layout already holds the one piece of the component it
    /// may.
    private var isUsedUp: Bool { isPlaced && part.standsOnce }

    /// Whether the tile shows the component down a sidebar, rather than a
    /// command's button.
    private var showsColumn: Bool { BrowserLayoutComponentSamples.standsInBothForms(part.kind) }

    /// The plate's shape, the canvas's.
    private var plate: RoundedRectangle {
        RoundedRectangle(cornerRadius: BrowserLayoutPlan.plateRadius, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: Self.gap) {
            picture
                // Fades as one image, so a card never shows the one behind it.
                .compositingGroup()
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
                .frame(height: showsColumn ? Self.columnHeight : Self.buttonHeight)
            Text(part.title)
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
                part: part, takesMore: takesMore, session: session, editor: editor,
                hoverChanged: { isHovering = $0 })
        }
        .animation(CrestMotion.hover, value: isHovering)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(part.title))
        .accessibilityValue(isPlaced ? Text("In the layout") : Text(""))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if takesMore { session.add(part) } }
    }

    /// The component on the Space's colours, down a sidebar or as a command's
    /// button, on its plate, lit as the canvas lights a piece under the
    /// pointer.
    private var picture: some View {
        Group {
            if showsColumn {
                BrowserLayoutComponentColumnSample(
                    kind: part.kind, size: samples.columnSize(of: part.kind),
                    room: CGSize(width: width, height: Self.columnHeight), pieces: pieces)
            } else {
                BrowserLayoutComponentRegistry(
                    part.kind, .picture(BrowserLayoutComponentPicture(part: part, pieces: pieces)))
            }
        }
        .background { plate.fill(isHovering && takesMore ? CrestColor.hover : CrestColor.chromeSurface) }
        .clipShape(plate)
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
}

extension BrowserLayoutEditorComponentTile: @MainActor Equatable {
    /// A tile is equal to one of the same component, placed alike, as wide,
    /// in the same editor: what it draws of the Space it reads itself.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.part == rhs.part && lhs.isPlaced == rhs.isPlaced && lhs.session === rhs.session
            && (lhs.editor == nil) == (rhs.editor == nil) && lhs.width == rhs.width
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

        var part: BrowserLayoutPart?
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
            guard let press, let part, let session, let editor, let window,
                hypot(event.locationInWindow.x - press.x, event.locationInWindow.y - press.y)
                    >= BrowserLayoutEditorTileGrip.liftDistance,
                let start = session.point(press, in: window),
                let location = session.point(event.locationInWindow, in: window)
            else { return }
            self.press = nil
            hoverChanged?(false)
            // Once lifted, the session follows the pointer to the release.
            editor.lift(part.unsized(id: UUID()), at: location, pressedAt: start)
            editor.move(to: location)
        }

        override func mouseUp(with event: NSEvent) {
            defer { press = nil }
            guard press != nil, let part, let session else { return }
            session.add(part)
        }
    }

    // MARK: - Static Variables

    /// How far a press moves before it picks a piece up.
    static let liftDistance: CGFloat = 3

    // MARK: - Variables

    let part: BrowserLayoutPart
    let takesMore: Bool
    let session: BrowserLayoutEditorSession
    let editor: BrowserLayoutEditorContext?
    let hoverChanged: (Bool) -> Void

    // MARK: - Actions - Hosting

    func makeNSView(context: Context) -> Grip {
        Grip()
    }

    func updateNSView(_ grip: Grip, context: Context) {
        grip.part = part
        grip.takesMore = takesMore
        grip.session = session
        grip.editor = editor
        grip.hoverChanged = hoverChanged
        grip.toolTip = String(localized: part.title)
    }
}
