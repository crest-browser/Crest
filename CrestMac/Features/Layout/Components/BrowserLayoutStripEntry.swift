import SwiftUI

/// One entry of the open tabs across a bar, at the width the strip's fit
/// gives it: a tab's chip; a folder's chip, which its tabs follow on a band of
/// its colour while it stands open, a folder inside on its own band; or a
/// split's outline. A hairline stands between two resting tabs and goes
/// beside a plate.
struct BrowserLayoutStripEntry: View {
    // MARK: - Static Variables

    /// How tall the hairline between two resting tabs stands.
    private static let seamHeight: CGFloat = 14

    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel
    let entry: BrowserLayoutStripFit.Entry
    let fit: BrowserLayoutStripFit
    /// The row before this one in its list or band, if any.
    let previous: SidebarRow?
    /// Whether the strip glides the selection to this entry's chips.
    let glidesSelection: Bool
    /// The tab chip the pointer is over, if any, which wears a plate.
    let hoveredID: UUID?
    let hover: (UUID, Bool) -> Void
    let willClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Actions - Presentation

    var body: some View {
        if entry.row.kind == .folder {
            folder
        } else if entry.row.kind == .split {
            BrowserLayoutSplitChip(
                model: model, space: space, row: entry.row, isRail: false, glidesSelection: glidesSelection,
                fit: fit, willClose: willClose)
        } else {
            BrowserLayoutTabChip(
                model: model, space: space, row: entry.row, isRail: false, glidesSelection: glidesSelection,
                showsTitle: fit.showsTitles, opensInRow: true, willClose: willClose
            )
            .frame(width: fit.share)
            .onHover { hover(entry.row.id, $0) }
            .overlay(alignment: .leading) {
                if showsSeam {
                    Rectangle()
                        .fill(CrestColor.subtleBorder)
                        .frame(width: CrestLayout.hairline, height: Self.seamHeight)
                        .offset(x: -BrowserLayoutStripFit.gap)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    /// The folder's chip, and its tabs after it on its band while it stands
    /// open, each growing in from 80% as it opens.
    private var folder: some View {
        HStack(spacing: BrowserLayoutStripFit.gap) {
            BrowserLayoutTabChip(
                model: model, space: space, row: entry.row, isRail: false, glidesSelection: glidesSelection,
                showsTitle: fit.showsTitles, opensInRow: true, willClose: willClose
            )
            .frame(width: fit.showsTitles ? entry.titledWidth : BrowserLayoutStripFit.minimumShare)
            ForEach(Array(entry.items.enumerated()), id: \.element.id) { index, item in
                BrowserLayoutStripEntry(
                    model: model, space: space, entry: item, fit: fit,
                    previous: index > 0 ? entry.items[index - 1].row : nil, glidesSelection: glidesSelection,
                    hoveredID: hoveredID, hover: hover, willClose: willClose
                )
                .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
            }
        }
        .padding(.horizontal, entry.isOpen ? BrowserLayoutStripFit.bandPadding : 0)
        // The band keeps to the chips' height, as every piece keeps to its
        // row, and reaches past them only at its ends.
        .modifier(
            BrowserFolderHighlightSurface(
                color: space.folders.model(entry.row.id)?.displayColor ?? .folderDefault,
                intensity: space.settings.look.folderColorIntensity,
                textColorMode: space.settings.look.shownTextColorMode,
                showsFill: entry.isOpen,
                showsBorders: BrowserDeviceAppearanceStore.shared[keyPath: BrowserFolderKind.folder.showsBorders],
                insetsSurface: false)
        )
        .animation(.spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion), value: entry.isOpen)
    }

    /// Whether a hairline stands before this tab: one follows a tab, and
    /// neither wears a plate.
    private var showsSeam: Bool {
        guard let previous, previous.kind == .tab, entry.row.kind == .tab else { return false }
        return [previous, entry.row].allSatisfy { row in
            row.id != hoveredID && !BrowserLayoutTabChip.shows(row, in: space, of: model)
        }
    }
}
