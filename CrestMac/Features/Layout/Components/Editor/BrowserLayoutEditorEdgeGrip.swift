import SwiftUI

/// A closed edge in the editor: a grip naming the region it opens, dragged
/// inward, clicked, or with a piece dropped on it, and while a piece is
/// dragged, the band along the edge it lands in, which lights up under the
/// piece.
struct BrowserLayoutEditorEdgeGrip: View {
    // MARK: - Static Variables

    /// How tall the grip's pill stands, a flat pill on the Space's colours.
    private static let gripHeight: CGFloat = 24

    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let edge: LayoutEdge
    /// Takes how far the grip has been dragged inward.
    let pull: (CGFloat) -> Void
    /// Takes how far inward the grip was let go.
    let release: (CGFloat) -> Void

    @State private var isHovering = false

    /// Whether a piece is being dragged, which shows the band.
    private var isDragging: Bool { session.status != nil }
    /// Whether the grip's drag holds its region open, which then stands in
    /// the grip's place.
    private var isOpening: Bool { session.opening != nil }
    /// Whether the dragged piece would land here.
    private var isTargeted: Bool { session.status?.target == .openEdge(edge) }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var band: RoundedRectangle {
        RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let isTargeted = isTargeted
        // The band takes the zone's own size; the grip, a turned label down
        // a side, draws over it without laying it out, so the band never
        // reaches into the tray beside it.
        ZStack {
            if isDragging {
                band
                    .fill(isTargeted ? CrestColor.selection : .primary.opacity(CrestOpacity.dropSlot))
                    .overlay {
                        if isTargeted { band.strokeBorder(CrestColor.selectedBorder, lineWidth: 1) }
                    }
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { grip.opacity(isOpening ? 0 : 1) }
        .overlay {
            if !isDragging {
                BrowserLayoutEditorPointerInput(
                    cursor: edge.isSide ? .resizeLeftRight : .resizeUpDown,
                    hover: { isHovering = $0 },
                    drag: { pull(inward($0)) },
                    dragEnd: { release(inward($0)) },
                    click: { _ in session.open(edge) }
                )
            }
        }
        .help(Text("Drag inward to open \(Text(edge.title)), or click"))
        .accessibilityElement()
        .accessibilityLabel(Text(edge.title))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { session.open(edge) }
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: session.status?.target)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: isHovering)
    }

    /// How far `translation` reaches into the window from the edge.
    private func inward(_ translation: CGSize) -> CGFloat {
        switch edge {
        case .leading: translation.width
        case .trailing: -translation.width
        case .top: translation.height
        default: -translation.height
        }
    }

    private var grip: some View {
        Label {
            Text(edge.title)
        } icon: {
            Image(systemName: "plus")
        }
        .labelStyle(.titleAndIcon)
        .font(.caption.weight(.semibold))
        .foregroundStyle(isTargeted || isHovering ? .primary : .secondary)
        .padding(.horizontal, 10)
        .frame(height: Self.gripHeight)
        .background {
            Capsule()
                .fill(isTargeted ? CrestColor.selection : isHovering ? CrestColor.selection : CrestColor.hover)
                .overlay {
                    Capsule().strokeBorder(
                        isHovering ? CrestColor.selectedBorder : CrestColor.subtleBorder,
                        lineWidth: CrestLayout.hairline)
                }
        }
        .fixedSize()
        .rotationEffect(edge.isSide ? .degrees(edge == .leading ? -90 : 90) : .zero)
        .scaleEffect(isTargeted ? 1.06 : 1)
    }
}
