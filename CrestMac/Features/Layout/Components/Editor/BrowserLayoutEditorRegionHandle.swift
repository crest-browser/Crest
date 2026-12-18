import AppKit
import SwiftUI

/// The handle on an open region's inner edge: a pill down a side's edge,
/// which a drag widens or narrows into a rail, or across a bar's. Clicked,
/// it opens the region's menu. A region that hides until pointed at shows
/// it beside the pill.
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

    // MARK: - Actions - Presentation

    var body: some View {
        let size =
            isSide
            ? CGSize(width: Self.thickness, height: Self.length)
            : CGSize(width: Self.length, height: Self.thickness)
        Capsule()
            .fill(isHovering ? AnyShapeStyle(CrestBrandTheme.accent) : AnyShapeStyle(.secondary))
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
                    click: { showMenu(from: $0) }
                )
            }
            .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: isHovering)
            .help(Text(resize != nil ? "Drag to resize. Click for options." : "Click for options."))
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

    // MARK: - Actions - Menu

    /// The region's menu, hung from the pill: whether it hides until the
    /// pointer reaches its edge. A bar that starts with the window's buttons
    /// stays on show.
    private func showMenu(from view: NSView) {
        let menu = NSMenu(title: String(localized: region.edge.title))
        menu.autoenablesItems = false
        let session = session
        let edge = region.edge
        let autoHides = region.autoHides
        menu.addItem(
            .layoutEditorItem(
                String(localized: "Hide Until Pointed At"), symbol: "eye.slash", isOn: autoHides,
                isEnabled: isSide || !BrowserLayoutPlan.startsWithWindowButtons(region.items)
            ) { session.setAutoHides(edge, !autoHides) })
        menu.popUp(positioning: nil, at: CGPoint(x: view.bounds.midX, y: view.bounds.midY), in: view)
    }
}
