import SwiftUI

/// The Space Switcher piece across a side's row or a bar: the Spaces in a
/// well that fits them, in the middle of the piece, as the sidebar's own
/// switcher holds them, in as many rows as the piece takes down a wide side.
///
/// Fit, the default, keeps each Space at its usual size until the well runs
/// out, then narrows them all together, down to half size; the well keeps
/// its height. Past that, or at a size the person fixed, arrows come in at
/// the well's ends and its track scrolls, keeping the shown Space in view.
struct BrowserLayoutSpaceWell: View {
    // MARK: - Variables

    let browser: BrowserStore
    let metrics: BrowserSpacePickerMetrics
    let selectSpace: (UUID) -> Void
    /// How many rows the piece takes, which the Spaces wrap into.
    var rows = 1

    @Environment(BrowserSidebarInteractionState.self) private var sidebarInteraction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let appearance = BrowserDeviceAppearanceStore.shared

    private var spaces: [BrowserSpaceIdentity] {
        browser.availableSpaces.map(BrowserSpaceIdentity.init(space:))
    }

    /// The well's style before it fits its Spaces: dots packed together, and
    /// either way keeping its height as its Spaces narrow.
    private var baseStyle: CrestSpaceIconPickerStyle {
        (appearance.spaceIcons.showsDots ? CrestSpaceIconPickerStyle.compact.dotted() : .compact).keepingHeight()
    }

    /// The rows the Spaces wrap into: the piece's, as many as there are
    /// Spaces at most.
    private var shownRows: Int {
        min(max(1, rows), max(1, browser.availableSpaces.count))
    }

    /// The well's height: its rows', or taller for Spaces fixed larger than
    /// usual.
    private var height: CGFloat {
        baseStyle.scaled(by: appearance.spaceIconSizing.largestScale(chosen: appearance.spaceIconScale))
            .inRows(shownRows).trackHeight
    }

    // MARK: - Actions - Drawing

    var body: some View {
        GeometryReader { geometry in
            let spaces = spaces
            let width = geometry.size.width
            // Each row fits its share of the Spaces.
            let perRow = baseStyle.inRows(shownRows).perRow(of: spaces.count)
            let scale = appearance.spaceIconSizing.scale(
                chosen: appearance.spaceIconScale, spaceCount: perRow, style: baseStyle, width: width)
            let style = baseStyle.scaled(by: scale).inRows(shownRows)
            BrowserSpaceSwitcherCompactPicker(
                spaces: spaces,
                selectedSpaceID: browser.selectedSpaceID,
                reorderState: sidebarInteraction.sidebarReorderState,
                metrics: metrics.scaled(by: scale),
                selectSpace: selectSpace,
                allocation: BrowserSpaceSwitcherCompactAllocation(
                    pickerViewportWidth: width, pickerContentWidth: style.contentWidth(spaceCount: perRow),
                    overflowButtonWidth: style.overflowButtonWidth),
                style: style
            )
            .frame(width: width, height: geometry.size.height)
        }
        .frame(height: height)
        // Icons and dots cross-fade, and the Spaces ease to their new size.
        .animation(CrestMotion.styleChange.unlessReducingMotion(reduceMotion), value: appearance.spaceIcons)
        .animation(CrestMotion.styleChange.unlessReducingMotion(reduceMotion), value: appearance.spaceIconSizing)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Spaces")
    }
}
