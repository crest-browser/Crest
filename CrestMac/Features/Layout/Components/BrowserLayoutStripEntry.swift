import SwiftUI

/// One entry of the open tabs across a bar, at the width the strip's fit
/// gives it: a tab's chip; a folder's heading on a band of its colour, which
/// its tabs follow on the band while it stands open, a folder inside on its
/// own band; or a split's outline. A hairline stands between two resting tabs and goes
/// beside a plate. While a chip is carried, the chips in a band part for it
/// and the band reaches over the room it makes.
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
    /// How far the chips in a band and the bands stand from their places
    /// while a chip is carried or lands.
    let motion: BrowserLayoutStripLift.Motion
    /// Whether this entry or a folder holding it is carried whole, so its
    /// chips ride on its sheet rather than wear the strip's selection.
    let isInsideCarried: Bool
    /// The chip a carried chip is held over, with its parts open, if any.
    let hold: BrowserLayoutStripHold?
    /// The tab chip the pointer is over, if any, which wears a plate.
    let hoveredID: UUID?
    let hover: (UUID, Bool) -> Void
    /// Tells the strip where a chip in a band, or a band's own chip, stands.
    let measured: (UUID, BrowserLayoutStripLift.Span) -> Void
    let willClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Whether the strip glides the selection to this entry's chips: all but
    /// the carried one, which rides on its own sheet.
    private var glidesSelection: Bool {
        !isInsideCarried && motion.carriedID != entry.row.id
    }

    // MARK: - Actions - Presentation

    var body: some View {
        if entry.row.kind == .folder {
            folder
        } else if entry.row.kind == .split {
            BrowserLayoutSplitChip(
                model: model, space: space, row: entry.row, isRail: false, glidesSelection: glidesSelection,
                fit: fit, willClose: willClose
            )
            .overlay { parts }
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
        }
    }

    /// The parts of this chip while a carried chip is held over it, laid
    /// across it as wide as the hold's zone.
    @ViewBuilder private var parts: some View {
        if let hold, hold.rowID == entry.id, hold.opensParts {
            BrowserSidebarTabDropParts(
                highlight: hold.highlight, cornerRadius: BrowserLayoutPlan.chipRadius,
                glide: CrestMotion.selectionGlide.unlessReducingMotion(reduceMotion)
            )
            .frame(width: hold.zone.length, height: BrowserLayoutGrid.plateHeight)
            .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
            .allowsHitTesting(false)
        }
    }

    /// The folder's heading on its band, and its tabs after it while it
    /// stands open, each growing in from 80% as it opens.
    private var folder: some View {
        HStack(spacing: BrowserLayoutStripFit.gap) {
            BrowserLayoutTabChip(
                model: model, space: space, row: entry.row, isRail: false, glidesSelection: glidesSelection,
                showsTitle: fit.showsTitles, opensInRow: true, willClose: willClose
            )
            .frame(width: fit.showsTitles ? entry.titledWidth : BrowserLayoutStripFit.minimumShare)
            .overlay {
                // A closed folder a carried chip is held over, which takes
                // it, wears the sidebar's drop outline.
                if let hold, hold.rowID == entry.id, !hold.opensParts {
                    BrowserFolderNestDropHighlight.Outline(cornerRadius: BrowserLayoutPlan.chipRadius)
                        .transition(.opacity)
                }
            }
            .modifier(
                BrowserLayoutTabStrip.Placed(
                    shift: motion.chips[entry.id] ?? 0, isAcross: true, isRaised: false,
                    measured: { measured(entry.id, $0) }))
            ForEach(Array(entry.items.enumerated()), id: \.element.id) { index, item in
                let isCarried = motion.carriedID == item.id
                let isBand = item.row.kind == .folder && item.isOpen
                BrowserLayoutStripEntry(
                    model: model, space: space, entry: item, fit: fit,
                    previous: index > 0 && motion.carriedID == nil ? entry.items[index - 1].row : nil,
                    motion: motion, isInsideCarried: isInsideCarried || isCarried, hold: hold,
                    hoveredID: hoveredID, hover: hover, measured: measured, willClose: willClose
                )
                .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
                .background {
                    // A carried chip rides on a sheet of its own over the chips it passes.
                    if isCarried {
                        CrestSurfaceLayer(
                            shape: RoundedRectangle(cornerRadius: BrowserLayoutPlan.chipRadius, style: .continuous))
                    }
                }
                .crestElevation(isCarried ? .lifted : nil)
                // A carried tab gives way to its favicon while a chip's
                // parts are open.
                .opacity(isCarried && hold != nil && item.row.kind == .tab ? 0 : 1)
                .modifier(
                    BrowserLayoutTabStrip.Placed(
                        shift: (isBand ? motion.entries : motion.chips)[item.id] ?? 0, isAcross: true,
                        isRaised: motion.raised.contains(item.id),
                        showsParts: hold.map { item.holds($0.rowID) } ?? false,
                        measured: { span in
                            // A band's own chip says where it stands.
                            if !isBand { measured(item.id, span) }
                        }))
            }
        }
        .padding(.horizontal, entry.isOpen ? BrowserLayoutStripFit.bandPadding : 0)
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
                insetsSurface: false, outset: reach, cornerRadius: BrowserLayoutPlan.chipRadius)
        )
        .animation(.spring(CrestMotion.selectionGlideSpring).unlessReducingMotion(reduceMotion), value: entry.isOpen)
    }

    /// How far the band's surface reaches past its chips at each end, over
    /// the room they make for a chip carried into it.
    private var reach: EdgeInsets {
        let reach = motion.bands[entry.id] ?? BrowserLayoutStripLift.Reach()
        return EdgeInsets(top: 0, leading: reach.leading, bottom: 0, trailing: reach.trailing)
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
