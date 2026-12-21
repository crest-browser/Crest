import SwiftUI

/// One entry of the open tabs across a bar, at the width the strip's fit
/// gives it: a tab's chip; a folder's heading on a band of its colour, which
/// its tabs follow on the band while it stands open, a folder inside on its
/// own band; or a split's outline. A hairline stands between two resting tabs and goes
/// beside a plate. Each is a row of the window's shared carry: while a lift
/// passes or leaves the strip, the chips step aside as the core places them
/// and a band reaches over the room they make; a chip the lift aims at the
/// middle of opens its parts, and a closed folder it lands inside wears the
/// sidebar's outline.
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
    /// Whether a folder holding this entry is carried whole, so its chips
    /// wear none of the strip's selection.
    let isInsideCarried: Bool
    /// The tab chip the pointer is over, if any, which wears a plate.
    let hoveredID: UUID?
    let hover: (UUID, Bool) -> Void
    let willClose: () -> Void

    @Environment(\.browserLayoutStripHolder) private var holder
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The row the carry knows this entry as.
    private var itemID: BrowserSidebarReorderItemID { BrowserLayoutStripHolder.itemID(of: entry.row) }

    /// Whether this entry is carried, or waits for the lift landing on it.
    private var hides: Bool { holder?.hides(itemID) ?? false }

    /// Whether the strip glides the selection to this entry's chips: all but
    /// a carried one's.
    private var glidesSelection: Bool { !isInsideCarried && !hides }

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            if entry.row.kind == .folder {
                folder
            } else if entry.row.kind == .split {
                BrowserLayoutSplitChip(
                    model: model, space: space, row: entry.row, isRail: false, glidesSelection: glidesSelection,
                    fit: fit, willClose: willClose
                )
                .overlay { parts }
                .modifier(BrowserLayoutStripRow.chip(entry.row))
                .modifier(BrowserLayoutStripStep(entry.row))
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
                .overlay { parts }
                .modifier(BrowserLayoutStripRow.chip(entry.row))
                .modifier(BrowserLayoutStripStep(entry.row))
            }
        }
        // An entry that shows the parts of a chip the lift aims at draws
        // over its neighbours.
        .zIndex(showsParts ? 1 : 0)
    }

    /// The parts of this chip while a lift aims at its middle, laid across
    /// it as wide as the core reaches them.
    private var parts: some View {
        ZStack {
            if let highlight = holder?.parts(of: itemID) {
                // The bubble under the carried favicon names the lit part.
                BrowserSidebarTabDropParts(
                    highlight: highlight, cornerRadius: BrowserLayoutPlan.chipRadius,
                    glide: CrestMotion.selectionGlide.unlessReducingMotion(reduceMotion), namesLitPart: false
                )
                .frame(minWidth: BrowserSidebarTabDrop.partsReach, maxWidth: .infinity)
                .frame(height: BrowserLayoutGrid.plateHeight)
                .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
            }
        }
        .animation(CrestMotion.selection.unlessReducingMotion(reduceMotion), value: holder?.parts(of: itemID)?.rowID)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Whether this entry is, or holds on its band, the chip whose parts the
    /// lift lights.
    private var showsParts: Bool {
        guard let rowID = holder?.state.tabDropHighlight?.rowID.rowID else { return false }
        return entry.holds(rowID)
    }

    /// The folder's heading on its band, and its tabs after it while it
    /// stands open, each growing in from 80% as it opens.
    private var folder: some View {
        let headingWidth = (fit.showsTitles ? entry.titledWidth : nil) ?? BrowserLayoutStripFit.minimumShare
        return HStack(spacing: BrowserLayoutStripFit.gap) {
            BrowserLayoutTabChip(
                model: model, space: space, row: entry.row, isRail: false, glidesSelection: glidesSelection,
                showsTitle: fit.showsTitles, opensInRow: true, willClose: willClose
            )
            .frame(width: fit.showsTitles ? entry.titledWidth : BrowserLayoutStripFit.minimumShare)
            // A closed folder takes a lift inside it, wearing the sidebar's
            // drop outline while it would.
            .modifier(entry.isOpen ? .nowhere : BrowserLayoutStripZone.folder(entry.id))
            .modifier(BrowserLayoutStripRow.heading(entry.row))
            .modifier(BrowserLayoutStripStep(entry.row))
            ForEach(Array(entry.items.enumerated()), id: \.element.id) { index, item in
                BrowserLayoutStripEntry(
                    model: model, space: space, entry: item, fit: fit,
                    previous: index > 0 ? entry.items[index - 1].row : nil,
                    isInsideCarried: isInsideCarried || hides, hoveredID: hoveredID, hover: hover, willClose: willClose
                )
                .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
            }
        }
        .padding(.horizontal, entry.isOpen ? BrowserLayoutStripFit.bandPadding : 0)
        // Past the leading half of its heading, a lift over the band lands
        // among what it shows.
        .modifier(
            entry.isOpen
                ? BrowserLayoutStripZone.band(
                    of: entry.id, leadingInset: BrowserLayoutStripFit.bandPadding + headingWidth / 2)
                : .nowhere
        )
        // The band keeps to the chips' height, as every piece keeps to its
        // row, and reaches past them only at its ends, so it wears their
        // corners.
        .modifier(
            BrowserFolderHighlightSurface(
                color: space.folders.model(entry.row.id)?.displayColor ?? .folderDefault,
                intensity: space.settings.look.folderColorIntensity,
                textColorMode: space.settings.look.shownTextColorMode,
                showsFill: true,
                showsBorders: BrowserDeviceAppearanceStore.shared[keyPath: BrowserFolderKind.folder.showsBorders],
                insetsSurface: false, outset: holder?.reach(ofBand: itemID) ?? EdgeInsets(),
                cornerRadius: BrowserLayoutPlan.chipRadius)
        )
        // The folder, band and all, is the row a lift of it carries.
        .modifier(BrowserLayoutStripRow.band(entry.row))
        .animation(.spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion), value: entry.isOpen)
        .animation(Animation.spring(CrestMotion.dragReorderSpring).unlessReducingMotion(reduceMotion), value: holder?.reach(ofBand: itemID))
    }

    /// Whether a hairline stands before this tab: one follows a tab, and
    /// neither wears a plate nor moves for a lift.
    private var showsSeam: Bool {
        guard holder?.state.isDragging != true, let previous, previous.kind == .tab, entry.row.kind == .tab
        else { return false }
        return [previous, entry.row].allSatisfy { row in
            row.id != hoveredID && !BrowserLayoutTabChip.shows(row, in: space, of: model)
        }
    }
}
