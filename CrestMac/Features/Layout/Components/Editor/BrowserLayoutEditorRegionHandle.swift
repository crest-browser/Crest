import AppKit
import SwiftUI

/// The handle on an open region's inner edge: a pill down a side's edge,
/// which a drag widens or narrows into a rail, or across a bar's. Clicked,
/// it picks the region, whose settings the editor's column shows. A region
/// that hides until pointed at shows it beside the pill.
struct BrowserLayoutEditorRegionHandle: View {
    // MARK: - Static Variables

    /// How long the pill runs along the edge.
    static let length: CGFloat = 46
    /// How thick the pill is.
    static let thickness: CGFloat = 5
    /// How far across the edge the handle takes the pointer.
    static let reach: CGFloat = 16
    /// How far the halo round the pill reaches.
    private static let halo: CGFloat = 3

    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let region: LayoutRegion
    /// Takes how far a side's handle has been dragged across, or nil for a
    /// bar's, which only clicks.
    let resize: ((CGFloat) -> Void)?
    let endResize: () -> Void

    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isSide: Bool { region.edge.isSide }
    private var isPicked: Bool { session.selected == .region(region.edge) }

    // MARK: - Actions - Presentation

    var body: some View {
        let size =
            isSide
            ? CGSize(width: Self.thickness, height: Self.length)
            : CGSize(width: Self.length, height: Self.thickness)
        Capsule()
            .fill(isHovering || isPicked ? AnyShapeStyle(CrestBrandTheme.accent) : AnyShapeStyle(.secondary))
            .frame(width: size.width, height: size.height)
            .background {
                Capsule().fill(CrestColor.hover).padding(-Self.halo)
            }
            .overlay(alignment: hiddenMarkAlignment) {
                if region.autoHides {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .offset(hiddenMarkOffset)
                        .help(Text("Hides until pointed at"))
                }
            }
            .frame(
                width: isSide ? Self.reach : Self.length + 2 * Self.reach,
                height: isSide ? Self.length + 2 * Self.reach : Self.reach
            )
            .contentShape(Rectangle())
            .overlay {
                BrowserLayoutEditorPointerInput(
                    cursor: resize != nil ? .resizeLeftRight : .pointingHand,
                    hover: { isHovering = $0 },
                    drag: resize.map { resize in { resize($0.width) } },
                    dragEnd: { _ in endResize() },
                    click: { _ in session.selected = .region(region.edge) }
                )
            }
            .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: isHovering)
            .help(Text(resize != nil ? "Drag to resize. Click for its settings." : "Click for its settings."))
            .accessibilityElement()
            .accessibilityLabel(Text(region.edge.title))
            .accessibilityValue(region.autoHides ? Text("Hides until pointed at") : Text("Always shown"))
            .accessibilityAction(named: Text("Hide Until Pointed At")) {
                session.setAutoHides(region.edge, !region.autoHides)
            }
    }

    /// The side of the pill away from the region, where the hidden mark
    /// stands.
    private var hiddenMarkAlignment: Alignment {
        switch region.edge {
        case .leading: .trailing
        case .trailing: .leading
        case .top: .bottom
        default: .top
        }
    }

    private var hiddenMarkOffset: CGSize {
        let gap: CGFloat = 14
        switch region.edge {
        case .leading: return CGSize(width: gap, height: 0)
        case .trailing: return CGSize(width: -gap, height: 0)
        case .top: return CGSize(width: 0, height: gap)
        default: return CGSize(width: 0, height: -gap)
        }
    }
}
