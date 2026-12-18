import AppKit
import SwiftUI

/// The grabber on an open region's inner edge: down a side's, which a drag
/// widens or narrows into a rail, or across a bar's, which a drag gives
/// another row or takes one away. Clicked, it picks the region, whose
/// settings the editor's column shows. A region that hides until pointed at
/// shows it beside the grabber.
struct BrowserLayoutEditorRegionHandle: View {
    // MARK: - Static Variables

    /// How long the grabber runs along the edge.
    static let length: CGFloat = 32
    /// How far across the edge the handle takes the pointer.
    static let reach: CGFloat = 16

    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let region: LayoutRegion
    /// Takes how far the handle has been dragged toward the page, which
    /// grows the region: across a side, or down a top bar and up a bottom
    /// one.
    let resize: (CGFloat) -> Void
    let endResize: () -> Void

    @State private var isHovering = false
    @State private var isHeld = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isSide: Bool { region.edge.isSide }
    private var isPicked: Bool { session.selected == .region(region.edge) }

    // MARK: - Actions - Presentation

    var body: some View {
        BrowserLayoutEditorGrabber(
            isVertical: isSide, length: Self.length, isHovered: isHovering, isHeld: isHeld || isPicked
        )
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
                cursor: isSide ? .resizeLeftRight : .resizeUpDown,
                hover: { isHovering = $0 },
                drag: { translation in
                    isHeld = true
                    resize(growth(translation))
                },
                dragEnd: { _ in
                    isHeld = false
                    endResize()
                },
                click: { _ in session.selected = .region(region.edge) }
            )
        }
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: isHovering)
        .help(Text(isSide ? "Drag to resize. Click for its settings." : "Drag for rows. Click for its settings."))
        .accessibilityElement()
        .accessibilityLabel(Text(region.edge.title))
        .accessibilityValue(region.autoHides ? Text("Hides until pointed at") : Text("Always shown"))
        .accessibilityAction(named: Text("Hide Until Pointed At")) {
            session.setAutoHides(region.edge, !region.autoHides)
        }
    }

    /// How far `translation` reaches toward the page from the region's
    /// inner edge.
    private func growth(_ translation: CGSize) -> CGFloat {
        switch region.edge {
        case .leading: translation.width
        case .trailing: -translation.width
        case .top: translation.height
        default: -translation.height
        }
    }

    /// The side of the grabber away from the region, where the hidden mark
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
