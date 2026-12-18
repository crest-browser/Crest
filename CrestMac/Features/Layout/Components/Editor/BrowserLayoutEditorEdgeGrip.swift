import SwiftUI

/// A closed edge in the editor: a grip naming the region a piece dropped on
/// it opens, and while a piece is dragged, the band along the edge it lands
/// in, which lights up under the piece.
struct BrowserLayoutEditorEdgeGrip: View {
    // MARK: - Static Variables

    /// How tall the grip's pill stands, a flat pill on the Space's colours.
    private static let gripHeight: CGFloat = 24

    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let edge: LayoutEdge

    /// Whether a piece is being dragged, which shows the band.
    private var isDragging: Bool { session.status != nil }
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
        .overlay { grip }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: session.status?.target)
    }

    private var grip: some View {
        Label {
            Text(edge.title)
        } icon: {
            Image(systemName: "plus")
        }
        .labelStyle(.titleAndIcon)
        .font(.caption.weight(.semibold))
        .foregroundStyle(isTargeted ? .primary : .secondary)
        .padding(.horizontal, 10)
        .frame(height: Self.gripHeight)
        .background {
            Capsule()
                .fill(isTargeted ? CrestColor.selection : CrestColor.hover)
                .overlay { Capsule().strokeBorder(CrestColor.subtleBorder, lineWidth: CrestLayout.hairline) }
        }
        .fixedSize()
        .rotationEffect(edge.isSide ? .degrees(edge == .leading ? -90 : 90) : .zero)
        .scaleEffect(isTargeted ? 1.06 : 1)
    }
}
