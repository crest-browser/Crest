import SwiftUI

/// A piece's page for each Space a swipe has in view, sliding through the
/// piece as the swipe goes, the way the sidebar's own pages do. Only the
/// shown Space's page takes the pointer.
struct BrowserLayoutSpacePages<Page: View>: View {
    // MARK: - Variables

    let model: BrowserRootModel
    /// Whether the pages follow a swipe; the layout editor shows the shown
    /// Space's alone.
    var follows = true
    /// Whether each page wears its own Space's ink, so the one a swipe leaves
    /// keeps it as it goes.
    var inks = true
    /// How far one Space's page stands from the next's.
    let step: CGFloat
    /// A Space's page, and whether it is the shown Space's.
    @ViewBuilder let page: (SpaceModel, Bool) -> Page

    // MARK: - Actions - Presentation

    var body: some View {
        let swipe = model.layoutSwipe
        let sample = follows ? swipe.sample : nil
        let shownID = model.browser.shownSpace?.id
        let spaceIDs = follows ? swipe.spaceIDs(shownID: shownID) : shownID.map { [$0] } ?? []
        ZStack(alignment: .topLeading) {
            ForEach(spaceIDs, id: \.self) { spaceID in
                if let space = model.browser.spaceModel(spaceID) {
                    Group {
                        if inks {
                            page(space, spaceID == shownID)
                                .modifier(SpaceColorScheme(branding: space.settings.look))
                        } else {
                            page(space, spaceID == shownID)
                        }
                    }
                    .modifier(BrowserLayoutSpacePage(sample: sample, spaceID: spaceID, step: step))
                    .allowsHitTesting(spaceID == shownID)
                    .accessibilityHidden(spaceID != shownID)
                }
            }
        }
        // A settling slide moves the pages on its own curve, wherever the
        // piece stands.
        .animation(follows ? swipe.settleAnimation : nil, value: sample)
    }
}
