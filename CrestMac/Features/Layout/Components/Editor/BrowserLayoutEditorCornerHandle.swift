import SwiftUI

/// The handle at a corner's inner tip, where a side and a bar meet. Dragged
/// along the bar, it gives the corner to the bar; along the side, to the
/// side. Clicked, it offers those and a corner of its own. While a piece is
/// dragged, it is where the piece goes into the corner, which then stands on
/// its own.
struct BrowserLayoutEditorCornerHandle: View {
    // MARK: - Static Variables

    static let size: CGFloat = 24
    /// How far the handle is dragged before the corner changes hands.
    private static let decidingDistance: CGFloat = 12

    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let corner: LayoutCorner
    let owner: LayoutCornerOwner
    let give: (LayoutCornerOwner) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsChoices = false
    @State private var isHovering = false

    /// Whether a piece is being dragged, which shows the handle as a place
    /// to drop it.
    private var isDragging: Bool { session.status != nil }

    /// Whether the dragged piece would land in the corner, which a piece
    /// dropped on it makes one of its own.
    private var isTargeted: Bool {
        guard let status = session.status, !status.isRefused, case .corner(corner, _) = status.target else {
            return false
        }
        return session.shown?.corners.contains { $0.corner == corner && $0.owner.holdsPieces } == false
    }

    // MARK: - Actions - Presentation

    var body: some View {
        Button {
            showsChoices = true
        } label: {
            knob
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .simultaneousGesture(
            DragGesture(minimumDistance: Self.decidingDistance)
                .onEnded { drag in
                    // Along the bar gives the corner to the bar; along the
                    // side, back to the side.
                    let alongBar = abs(drag.translation.width) > abs(drag.translation.height)
                    give(alongBar ? .bar : .side)
                }
        )
        .crestPopover(isPresented: $showsChoices, arrowEdge: corner.bar == .top ? .bottom : .top) {
            choices
        }
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: session.status?.target)
        .help(Text("Drag along the bar or the sidebar to give it this corner"))
        .accessibilityLabel(Text("Corner"))
        .accessibilityValue(Text(title(of: owner)))
    }

    private var knob: some View {
        ZStack {
            Circle()
                .fill(isTargeted ? CrestColor.selection : .clear)
                .background { CrestSurfaceLayer(shape: Circle()) }
                .overlay {
                    Circle().strokeBorder(
                        isTargeted || isHovering ? CrestColor.selectedBorder : CrestBrandTheme.line,
                        lineWidth: isTargeted ? 1 : CrestLayout.hairline)
                }
            Image(systemName: isDragging ? "plus" : owner.symbol)
                .font(.system(size: 10, weight: .semibold))
                .scaleEffect(x: isDragging ? 1 : mirror.x, y: isDragging ? 1 : mirror.y)
                .foregroundStyle(isTargeted || isHovering ? .primary : .secondary)
        }
        .frame(width: Self.size, height: Self.size)
        .scaleEffect(isTargeted ? 1.25 : 1)
        .crestElevation(.control)
        .contentShape(Circle())
    }

    /// The owners the corner can go to, each named for the edge it is.
    private var choices: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(LayoutCornerOwner.all, id: \.tag) { choice in
                Button {
                    showsChoices = false
                    give(choice)
                } label: {
                    HStack(spacing: CrestSpacing.small) {
                        Image(systemName: choice.symbol)
                            .scaleEffect(x: mirror.x, y: mirror.y)
                            .frame(width: 18)
                        Text(title(of: choice))
                        Spacer(minLength: CrestSpacing.medium)
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.semibold))
                            .opacity(choice == owner ? 1 : 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
                    .crestHoverSurface(isSelected: choice == owner)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .frame(width: 210)
    }

    /// What `owner` is called at this corner: the side's and the bar's own
    /// names, or a corner of its own.
    private func title(of owner: LayoutCornerOwner) -> String {
        if owner == .side { return String(localized: corner.side.title) }
        if owner == .bar { return String(localized: corner.bar.title) }
        return String(localized: owner.title)
    }

    /// The owner's symbol turned to face this corner: they are drawn for
    /// the top leading one.
    private var mirror: (x: CGFloat, y: CGFloat) {
        (corner.side == .leading ? 1 : -1, corner.bar == .top ? 1 : -1)
    }
}
