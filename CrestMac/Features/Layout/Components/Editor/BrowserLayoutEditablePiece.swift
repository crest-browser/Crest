import SwiftUI

/// A piece in the layout editor: it rests on a plate and rocks gently while
/// the editor shows, drags to another place, which leaves its slot open
/// where it would land, offers its sizes in its context menu, and on hover a
/// badge that removes it. The control it stands for doesn't act while it is
/// edited.
struct BrowserLayoutEditablePiece<Content: View>: View {
    // MARK: - Static Variables

    /// How often a piece rocks each second.
    private static var wiggleFrequency: Double { 3.2 }
    /// The widest a piece rocks: a wider one, as the Space's tabs are,
    /// holds still, as a large widget does on the Home Screen.
    private static var widestWiggling: CGFloat { 160 }
    /// The size of the badge that removes the piece.
    static var badgeSize: CGFloat { 18 }
    /// The corners of a piece's plate.
    static var plateRadius: CGFloat { CrestRadius.compact + 2 }
    /// The narrowest room that shows a plate; squeezed narrower, it is the
    /// gap it keeps.
    private static var flexiblePlateWidth: CGFloat { 24 }

    // MARK: - Variables

    let piece: LayoutPiece
    let form: BrowserLayoutPieceForm
    let editor: BrowserLayoutEditorContext
    /// Whether the piece rests on a plate of its own, rather than on the
    /// card of a stack it shares.
    var isPlated = true
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var width: CGFloat = 40
    /// How far the piece's top is below the window's, so its badge stays in it.
    @State private var top: CGFloat = 0
    @State private var isHovering = false

    private var session: BrowserLayoutEditorSession { editor.session }
    /// Whether this is the piece being dragged, which leaves its slot open.
    private var isLifted: Bool { session.drag?.piece.id == piece.id }

    /// Whether the piece is carried, or settling into its slot, where the
    /// editor draws it floating instead.
    private var isFloating: Bool { isLifted || session.landing?.piece.id == piece.id }

    /// The sizes the piece can take where it stands.
    private var span: LayoutSpan? {
        form.isAcross ? (piece.kind.bar ?? piece.kind.side) : (piece.kind.side ?? piece.kind.bar)
    }

    private var wiggles: Bool {
        !reduceMotion && !isLifted && width <= Self.widestWiggling
    }

    /// How far the piece rocks, less the wider it is, so a long field only
    /// shivers where a button rocks.
    private var wiggleDegrees: Double {
        min(1.1, 40 / Double(max(width, 1)))
    }

    /// Each piece rocks out of step with its neighbors.
    private var wigglePhase: Double {
        Double(abs(piece.id.hashValue % 628)) / 100
    }

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Self.plateRadius, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        TimelineView(.animation(paused: !wiggles)) { timeline in
            let seconds = timeline.date.timeIntervalSinceReferenceDate
            // The plate is the piece's cells.
            content()
                .allowsHitTesting(false)
                .clipShape(plateShape)
                .opacity(isFloating ? 0 : 1)
                .background { plate }
                .rotationEffect(
                    .degrees(
                        wiggles ? wiggleDegrees * sin(seconds * 2 * .pi * Self.wiggleFrequency + wigglePhase) : 0))
        }
        .overlay {
            // The piece the keyboard has picked.
            if session.selection == piece.id, !isLifted {
                plateShape.strokeBorder(CrestBrandTheme.accent, lineWidth: 2)
            }
        }
        .overlay(alignment: .topTrailing) { removeBadge }
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named(BrowserLayoutEditorView.space))
        } action: { frame in
            width = frame.width
            top = frame.minY
            session.frames.pieces[piece.id] = frame
            if isLifted, session.slot != frame { session.slot = frame }
        }
        .gesture(carrying)
        .contextMenu { menu }
        .help(Text(piece.kind.title))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(piece.kind.title))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text("Move Earlier")) { session.step(piece, backwards: true) }
        .accessibilityAction(named: Text("Move Later")) { session.step(piece, backwards: false) }
        .accessibilityAction(named: Text("Remove")) { session.remove(piece) }
    }

    /// What the piece rests on: the slot it leaves open while it is dragged,
    /// as a sidebar row does, or its plate, which hovering lifts.
    @ViewBuilder private var plate: some View {
        if isLifted {
            plateShape.fill(.primary.opacity(CrestOpacity.dropSlot))
        } else if isPlated, piece.kind != .flexibleSpace || width >= Self.flexiblePlateWidth {
            plateShape.fill(isHovering ? CrestColor.hover : CrestColor.chromeSurface)
        }
    }

    @ViewBuilder private var removeBadge: some View {
        if !piece.kind.isRequired, isHovering, session.drag == nil {
            Button {
                session.remove(piece)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.primary)
                    .frame(width: Self.badgeSize, height: Self.badgeSize)
                    .background {
                        CrestSurfaceLayer(shape: Circle())
                            .overlay { Circle().strokeBorder(CrestColor.subtleBorder, lineWidth: 0.5) }
                    }
                    .crestElevation(.control)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .onHover { if $0 { isHovering = true } }
            .offset(x: 6, y: max(-6, 1 - top))
            .help(Text("Remove \(Text(piece.kind.title))"))
            .accessibilityHidden(true)
            .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
        }
    }

    /// Picks the piece up. The session follows the pointer from then on,
    /// as this view goes once the piece moves to another region.
    private var carrying: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named(BrowserLayoutEditorView.space))
            .onChanged { value in
                guard session.drag == nil else { return }
                editor.lift(piece, at: value.location, pressedAt: value.startLocation)
                editor.move(to: value.location)
            }
            .onEnded { value in editor.release(at: value.location) }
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
