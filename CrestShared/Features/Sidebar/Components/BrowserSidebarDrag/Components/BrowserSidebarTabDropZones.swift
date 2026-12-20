import SwiftUI

/// The parts a saved or open tab's row, or a split's one row, shows while a lift over
/// its middle would make a split or a folder with it: each part pictures what
/// letting go there makes, and the one under the pointer is lit. The bubble
/// under the carried favicon names it. The parts grow in as the lift reaches
/// the row, and the lit plate glides from part to part.
///
/// Which parts stand, and which is lit, is resolved by
/// `BrowserSidebarReorderState` from the core's drop targets and the measured
/// geometry; this view reads the answer itself, so only it redraws as the
/// pointer moves, never the row it lies over.
struct BrowserSidebarTabDropZones: View {
    // MARK: - Variables

    let state: BrowserSidebarReorderState
    let rowID: BrowserSidebarReorderItemID
    /// How far the row's surface stands in from its bounds on either side.
    var inset: CGFloat = 0
    /// How many layers hold the row, whose surface's corners tighten with
    /// each; the parts' corners follow.
    var depth = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let highlight = state.tabDropHighlight, highlight.rowID == rowID {
                BrowserSidebarTabDropParts(
                    highlight: highlight, cornerRadius: cornerRadius, glide: glide, namesLitPart: false
                )
                .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
            }
        }
        .animation(CrestMotion.selection.unlessReducingMotion(reduceMotion), value: state.tabDropHighlight?.rowID)
        .padding(.horizontal, inset)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var cornerRadius: CGFloat {
        BrowserSidebarMetrics.layerCornerRadius(depth: depth)
    }

    private var glide: Animation? {
        CrestMotion.selectionGlide.unlessReducingMotion(reduceMotion)
    }
}

/// The ground over a row or a chip, the parts across it and the lit plate,
/// which glides from part to part. The tab strip across a bar draws them over
/// the chip a carried chip is held still on, and names the lit part on it;
/// the sidebar names it in a bubble under the carried favicon instead.
struct BrowserSidebarTabDropParts: View {
    // MARK: - Static Variables

    /// The room between two parts.
    private static let gap: CGFloat = 3
    /// How far each part stands in from the row's edge.
    private static let inset: CGFloat = 2
    /// How strongly the lit part wears the drop indicator's color.
    private static let litFillOpacity = 0.22

    // MARK: - Variables

    let highlight: BrowserSidebarTabDrop.Highlight
    let cornerRadius: CGFloat
    let glide: Animation?
    /// Whether the lit part carries its name where it has the room.
    var namesLitPart = true

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        GeometryReader { proxy in
            let count = CGFloat(highlight.parts.count)
            let gap = Self.gap
            let inset = Self.inset
            let width = max(0, (proxy.size.width - inset * 2 - gap * (count - 1)) / count)
            let height = max(0, proxy.size.height - inset * 2)
            let partShape = RoundedRectangle(cornerRadius: max(0, cornerRadius - inset), style: .continuous)
            ZStack(alignment: .topLeading) {
                ForEach(Array(highlight.parts.enumerated()), id: \.offset) { index, _ in
                    partShape
                        .fill(Color.primary.opacity(CrestOpacity.hover))
                        .overlay { partShape.strokeBorder(CrestColor.subtleBorder, lineWidth: CrestLayout.hairline) }
                        .frame(width: width, height: height)
                        .offset(x: inset + CGFloat(index) * (width + gap), y: inset)
                }
                partShape
                    .fill(CrestColor.dropIndicator.opacity(Self.litFillOpacity))
                    .overlay { partShape.strokeBorder(CrestColor.dropIndicator, lineWidth: 1.5) }
                    .frame(width: width, height: height)
                    .offset(x: inset + CGFloat(highlight.lit) * (width + gap), y: inset)
                    .animation(glide, value: highlight.lit)
                ForEach(Array(highlight.parts.enumerated()), id: \.offset) { index, part in
                    BrowserSidebarTabDropPartLabel(part: part, isLit: index == highlight.lit, isNamed: namesLitPart)
                        .frame(width: width, height: height)
                        .offset(x: inset + CGFloat(index) * (width + gap), y: inset)
                }
            }
        }
        .background { shape.fill(.regularMaterial) }
        .clipShape(shape)
    }
}

/// What a part makes, pictured, and named while lit where the part has the
/// room and `isNamed` asks for it.
private struct BrowserSidebarTabDropPartLabel: View {
    let part: BrowserSidebarTabDrop.Part
    let isLit: Bool
    let isNamed: Bool

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CrestSpacing.small) {
                BrowserSidebarTabDropPartPicture(part: part)
                if isLit && isNamed {
                    Text(part.title)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            BrowserSidebarTabDropPartPicture(part: part)
        }
        .foregroundStyle(.primary)
        .opacity(isLit ? 1 : 0.7)
    }
}

/// What a part makes: a picture of the split's tabs, the carried one filled,
/// or a folder.
struct BrowserSidebarTabDropPartPicture: View {
    let part: BrowserSidebarTabDrop.Part

    var body: some View {
        if part.makesFolder {
            Image(systemName: "folder.badge.plus")
                .imageScale(.medium)
        } else {
            HStack(spacing: 2) {
                ForEach(0..<part.slots, id: \.self) { slot in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Color.primary.opacity(slot == part.carriedSlot ? 1 : 0.3))
                        .frame(width: 7, height: 8)
                }
            }
            .padding(2.5)
            .overlay {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.85), lineWidth: 1.2)
            }
        }
    }
}
