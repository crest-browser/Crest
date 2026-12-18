import AppKit
import SwiftUI

/// The grabber on an open region's inner edge: down a side's, which a drag
/// widens or narrows into a rail, or across a bar's, which a drag gives
/// another row or takes one away. Clicked, it picks the region, whose
/// settings the editor's column shows. While it is dragged, the count of
/// columns or rows it stands at shows beside the grabber; at rest, a region
/// that hides until pointed at shows that there instead.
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
    /// The columns or rows the region stands at while it is being sized,
    /// by its grabber or by the edge's as it opens.
    private var readout: Text?
    /// Whether the drag has gone past where its region stops shrinking.
    private var isAtLimit = false

    @State private var isHovering = false
    @State private var isHeld = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isSide: Bool { region.edge.isSide }
    private var isPicked: Bool { session.selected == .region(region.edge) }

    // MARK: - Mutators

    /// The handle showing `readout`, the columns or rows its region stands
    /// at, while the region is being sized, in red while `isAtLimit`, past
    /// where the region stops.
    func readout(_ readout: Text?, isAtLimit: Bool = false) -> Self {
        var handle = self
        handle.readout = readout
        handle.isAtLimit = isAtLimit
        return handle
    }

    // MARK: - Actions - Presentation

    var body: some View {
        BrowserLayoutEditorGrabber(
            isVertical: isSide, length: Self.length, isHovered: isHovering,
            isHeld: isHeld || isPicked || readout != nil, isAtLimit: isAtLimit
        )
        .overlay(alignment: hiddenMarkAlignment) {
            if let readout {
                readoutChip(readout)
            } else if region.autoHides {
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
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: readout == nil)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: isAtLimit)
        .help(Text(isSide ? "Drag to resize. Click for its settings." : "Drag for rows. Click for its settings."))
        .accessibilityElement()
        .accessibilityLabel(Text(region.edge.title))
        .accessibilityValue(region.autoHides ? Text("Hides until pointed at") : Text("Always shown"))
        .accessibilityAction(named: Text("Hide Until Pointed At")) {
            session.setAutoHides(region.edge, !region.autoHides)
        }
    }

    /// The count, on paper like the size chip of a piece, standing clear of
    /// the grabber on the page's side.
    private func readoutChip(_ readout: Text) -> some View {
        readout
            .font(.system(size: 11, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(isAtLimit ? BrowserLayoutEditorGrabber.limit : CrestBrandPalette.ink)
            .padding(.horizontal, 8)
            .frame(height: BrowserLayoutEditorSizeChip.height)
            .background { Capsule().fill(CrestBrandPalette.paper) }
            .crestElevation(.control)
            .fixedSize()
            // Hung from the grabber's page-side edge, it reaches onto the page.
            .frame(width: isSide ? 0 : nil, height: isSide ? nil : 0, alignment: readoutAnchor)
            .offset(readoutOffset)
            .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
            .accessibilityHidden(true)
    }

    /// Where the count hangs from the grabber's page-side edge: by its own
    /// edge toward the region, so it reaches away from it.
    private var readoutAnchor: Alignment {
        switch region.edge {
        case .leading: .leading
        case .trailing: .trailing
        case .top: .top
        default: .bottom
        }
    }

    /// How far the count stands from the handle's edge on the page's side.
    private var readoutOffset: CGSize {
        let gap: CGFloat = 4
        switch region.edge {
        case .leading: return CGSize(width: gap, height: 0)
        case .trailing: return CGSize(width: -gap, height: 0)
        case .top: return CGSize(width: 0, height: gap)
        default: return CGSize(width: 0, height: -gap)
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
