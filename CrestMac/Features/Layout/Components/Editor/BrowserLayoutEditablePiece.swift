import SwiftUI

/// A piece in the layout editor: it wiggles while the editor shows, drags to
/// another place, takes a badge that removes it, and offers its sizes in its
/// context menu. The control it stands for doesn't act while it is edited.
struct BrowserLayoutEditablePiece<Content: View>: View {
    // MARK: - Static Variables

    /// How often a piece rocks each second.
    private static var wiggleFrequency: Double { 3.2 }

    // MARK: - Variables

    let piece: LayoutPiece
    let form: BrowserLayoutPieceForm
    let editor: BrowserLayoutEditorContext
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var width: CGFloat = 40
    /// How far the piece's top is below the window's, so its badge stays in it.
    @State private var top: CGFloat = 0
    @State private var isHovering = false

    private var session: BrowserLayoutEditorSession { editor.session }
    private var isLifted: Bool { session.drag?.piece.id == piece.id }

    /// The sizes the piece can take where it stands.
    private var span: LayoutSpan? {
        form.isAcross ? (piece.kind.bar ?? piece.kind.side) : (piece.kind.side ?? piece.kind.bar)
    }

    /// How far the piece rocks, less the wider it is, so a long field only
    /// shivers where a button rocks.
    private var wiggleDegrees: Double {
        min(1.3, 46 / Double(max(width, 1)))
    }

    /// Each piece rocks out of step with its neighbors.
    private var wigglePhase: Double {
        Double(abs(piece.id.hashValue % 628)) / 100
    }

    // MARK: - Actions - Presentation

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || isLifted)) { timeline in
            let seconds = timeline.date.timeIntervalSinceReferenceDate
            content()
                .allowsHitTesting(false)
                .padding(2)
                .background {
                    RoundedRectangle(cornerRadius: CrestRadius.compact + 2, style: .continuous)
                        .fill(Color.primary.opacity(isHovering ? 0.10 : 0.05))
                }
                .rotationEffect(
                    .degrees(
                        reduceMotion || isLifted
                            ? 0 : wiggleDegrees * sin(seconds * 2 * .pi * Self.wiggleFrequency + wigglePhase)))
        }
        .opacity(isLifted ? 0.28 : 1)
        .overlay(alignment: .topLeading) { removeBadge }
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named(BrowserLayoutEditorView.space))
        } action: { frame in
            width = frame.width
            top = frame.minY
            session.frames.pieces[piece.id] = frame
        }
        .gesture(drag)
        .contextMenu { menu }
        .help(Text(piece.kind.title))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(piece.kind.title))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text("Remove")) { session.remove(piece) }
    }

    @ViewBuilder private var removeBadge: some View {
        if !piece.kind.isRequired, !isLifted {
            Button {
                session.remove(piece)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(CrestBrandTheme.surface)
                    .frame(width: 16, height: 16)
                    .background { Circle().fill(Color.primary.opacity(0.75)) }
            }
            .buttonStyle(.plain)
            .offset(x: -5, y: max(-5, 2 - top))
            .help(Text("Remove \(Text(piece.kind.title))"))
            .accessibilityHidden(true)
            .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named(BrowserLayoutEditorView.space))
            .onChanged { value in
                if session.drag == nil { session.lift(piece, at: value.location, pressedAt: value.startLocation) }
                session.move(to: value.location, over: editor.target(value.location))
            }
            .onEnded { value in session.release(at: value.location, over: editor.target(value.location)) }
    }

    // MARK: - Actions - Menu

    @ViewBuilder private var menu: some View {
        Group {
            if let span, span.maximum > span.minimum {
                ForEach(span.minimum...span.maximum, id: \.self) { units in
                    Button {
                        session.resize(piece, units: units, grows: false)
                    } label: {
                        Label(
                            "Size \(units)",
                            systemImage: piece.units == units && !piece.grows ? "checkmark" : "square.resize")
                    }
                }
            }
            if let span, span.grows, form.isAcross {
                Button {
                    session.resize(piece, units: piece.units, grows: !piece.grows)
                } label: {
                    Label("Fill Row", systemImage: piece.grows ? "checkmark" : "arrow.left.and.right")
                }
            }
            if !piece.kind.isRequired {
                Divider()
                Button(role: .destructive) {
                    session.remove(piece)
                } label: {
                    Label("Remove", systemImage: "minus.circle")
                }
            }
        }
        .crestMenuActionLabelStyle()
    }
}

/// The window's buttons as the layout editor draws them: three lights where
/// the window's own stand, which hide while it edits.
struct BrowserLayoutWindowButtonsGlyph: View {
    // MARK: - Actions - Presentation

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { _ in
                Circle()
                    .fill(Color.primary.opacity(0.28))
                    .frame(width: 12, height: 12)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }
}
