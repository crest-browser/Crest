import SwiftUI

/// A layout's pinned extensions across a bar or a row, or down a rail: the
/// shown Space's, and while a Space swipe moves, those of each Space it has
/// in view, paging with their Space as its pinned tabs do.
///
/// At rest the shown Space's measure themselves, and stay in place with
/// none pinned, so the Space's profile is ready for them. While a swipe
/// moves, the line eases from the length of the one Space's to the other's,
/// so the room beside them gives and takes as it goes.
struct BrowserLayoutExtensionPages<Pins: View>: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let form: BrowserLayoutPieceForm
    /// How far a Space's pins reach along the line.
    let reach: (SpaceModel) -> CGFloat
    /// A Space's pins.
    @ViewBuilder let pins: (SpaceModel) -> Pins

    @Environment(\.browserLayoutGrid) private var grid
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Actions - Presentation

    var body: some View {
        let swipe = model.layoutSwipe
        let shownID = model.browser.shownSpace?.id
        let length = easedLength
        ZStack(alignment: .topLeading) {
            ForEach(swipe.spaceIDs(shownID: shownID), id: \.self) { spaceID in
                if let space = model.browser.spaceModel(spaceID) {
                    page(space, isShown: spaceID == shownID)
                }
            }
        }
        // A settling slide moves the pages on its own curve, wherever the
        // piece stands.
        .animation(swipe.settleAnimation, value: swipe.sample)
        .frame(width: form.isAcross ? length : nil, height: form.isAcross ? nil : length, alignment: .topLeading)
        .modifier(BrowserLayoutSpacePageEnds(travel: swipe.travel, softens: !reduceMotion && swipe.sample != nil))
    }

    /// The line's length while a swipe moves, eased from the Space it leaves
    /// to the one it heads for; nil at rest, where the pins measure
    /// themselves.
    private var easedLength: CGFloat? {
        guard let sample = model.layoutSwipe.sample,
            let leading = model.browser.spaceModel(sample.leadingID),
            let trailing = model.browser.spaceModel(sample.trailingID)
        else { return nil }
        let start = reach(leading)
        let end = reach(trailing)
        return start == end ? start : sample.ease(start, end)
    }

    /// `space`'s pins, where a swipe places them: across, each Space's at
    /// its own length, the one a gap after the other; down a rail, a rail's
    /// width apart. Where motion is reduced they fade instead.
    private func page(_ space: SpaceModel, isShown: Bool) -> some View {
        let sample = model.layoutSwipe.sample
        let step =
            form.isAcross
            ? (sample.flatMap { model.browser.spaceModel($0.leadingID) }.map(reach) ?? 0) + grid.gap
            : BrowserLayoutPlan.unit
        return pins(space)
            // Each page wears its own Space's ink, so the one a swipe leaves
            // keeps it as it goes.
            .modifier(SpaceColorScheme(branding: space.settings.look))
            // Across, each page keeps its own length whatever the line's;
            // down a rail the pins wrap at its width.
            .fixedSize(horizontal: form.isAcross, vertical: false)
            .modifier(BrowserLayoutSpacePage(sample: sample, spaceID: space.id, step: step))
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
    }
}
