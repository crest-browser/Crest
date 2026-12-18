import SwiftUI

/// A closed edge in the editor: a grip naming the region a piece dropped on
/// it opens, and while a piece is dragged, the band along the edge it lands
/// in, which lights up under the piece.
struct BrowserLayoutEditorEdgeGrip: View {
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
        ZStack {
            if isDragging {
                band
                    .fill(isTargeted ? CrestColor.selection : .primary.opacity(CrestOpacity.dropSlot))
                    .overlay {
                        if isTargeted { band.strokeBorder(CrestColor.selectedBorder, lineWidth: 1) }
                    }
                    .transition(.opacity)
            }
            grip
        }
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
        .padding(.vertical, 4)
        .background {
            CrestSurfaceLayer(shape: Capsule())
                .overlay { Capsule().strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
        }
        .crestElevation(.control)
        .fixedSize()
        .rotationEffect(edge.isSide ? .degrees(edge == .leading ? -90 : 90) : .zero)
        .scaleEffect(isTargeted ? 1.06 : 1)
    }
}
