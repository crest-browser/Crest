import SwiftUI

/// One component in the editor's tray: a picture of it as it looks across a
/// bar, and its name. Dragged out, it becomes a new piece where it lands;
/// clicked, it goes where it first fits. One the layout already places, and
/// may place only once, shows a check and stays in the tray.
struct BrowserLayoutEditorComponentTile: View {
    // MARK: - Static Variables

    /// The width a wide component is drawn at before it is scaled into the
    /// tile.
    private static let pictureWidth: CGFloat = 210
    /// How far a wide component is scaled down into the tile.
    private static let pictureScale: CGFloat = 0.56
    /// The height of the plate the picture lies on.
    private static let plateHeight: CGFloat = 46

    // MARK: - Variables

    let kind: LayoutPieceKind
    let isPlaced: Bool
    let session: BrowserLayoutEditorSession
    let pieces: BrowserLayoutPieceContext
    let editor: BrowserLayoutEditorContext?

    @State private var isHovering = false
    /// The identity of the piece a drag out of the tile makes, kept while
    /// the drag lasts.
    @State private var dragged: UUID?

    private var takesMore: Bool {
        editor != nil && (kind.allowsMany || !isPlaced)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: 6) {
            picture
            Text(kind.title)
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(takesMore ? .primary : .secondary)
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .crestInteractiveSurface(
            isSelected: false, isHovering: isHovering && takesMore, cornerRadius: CrestRadius.control,
            showsRestingSurface: false
        )
        .overlay(alignment: .topTrailing) {
            if isPlaced {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 15))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, CrestBrandTheme.accent)
                    .padding(3)
                    .help(Text("In the layout"))
            }
        }
        .opacity(takesMore || kind.isRequired ? 1 : 0.75)
        .contentShape(RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous))
        .onHover { isHovering = $0 }
        .onTapGesture { if takesMore { session.add(kind) } }
        .gesture(drag, including: takesMore ? .all : .subviews)
        .help(Text(kind.title))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(kind.title))
        .accessibilityValue(isPlaced ? Text("In the layout") : Text(""))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if takesMore { session.add(kind) } }
    }

    /// The component on the Space's colors: a button as its glyph, at the
    /// size it draws in a bar, and anything wider as it draws across a bar,
    /// scaled into the tile.
    private var picture: some View {
        Group {
            if kind.controlWidth != nil {
                Image(systemName: kind.symbol)
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 28, height: 28)
            } else if kind == .flexibleSpace {
                BrowserLayoutPiecePlaceholder(kind: kind, form: .bar)
                    .frame(width: 60, height: 24)
            } else {
                BrowserLayoutPieceView(piece: sample, form: .bar, context: pieces.lifted)
                    .frame(width: Self.pictureWidth, height: BrowserLayoutPlan.rowHeight)
                    .scaleEffect(Self.pictureScale)
                    .frame(
                        width: Self.pictureWidth * Self.pictureScale,
                        height: BrowserLayoutPlan.rowHeight * Self.pictureScale)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.plateHeight)
        .background {
            BrowserRootBackdrop(space: pieces.model.browser.shownSpace, spaces: pieces.model.browser.availableSpaces)
        }
        .modifier(
            SpacePagerColorScheme(spaces: pieces.sidebar.availableSpaces, shown: pieces.model.browser.shownSpace)
        )
        .clipShape(RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous)
                .strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline)
        }
        .allowsHitTesting(false)
    }

    /// The component at the size it starts at across a bar.
    private var sample: LayoutPiece {
        let span = kind.bar ?? kind.side
        return LayoutPiece(id: UUID(uuid: UUID_NULL), kind: kind, units: span?.standard ?? 1, grows: false)
    }

    // MARK: - Actions - Dragging

    private var drag: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named(BrowserLayoutEditorView.space))
            .onChanged { value in
                guard let editor else { return }
                let id = dragged ?? UUID()
                if dragged == nil {
                    dragged = id
                    session.lift(kind.unsized(id: id), at: value.location, pressedAt: value.startLocation)
                }
                session.move(to: value.location, over: editor.target(value.location))
            }
            .onEnded { value in
                dragged = nil
                guard let editor else { return }
                session.release(at: value.location, over: editor.target(value.location))
            }
    }
}
