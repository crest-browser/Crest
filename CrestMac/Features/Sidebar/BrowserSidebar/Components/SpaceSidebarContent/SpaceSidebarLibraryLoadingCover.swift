import SwiftUI

/// The cover a page wears while it opens, laid over a Library list that has
/// waited long enough to notice for its rows: the Space's colours stay, and
/// the shimmer passes down the list until the rows arrive, then the cover
/// dissolves into them.
struct SpaceSidebarLibraryLoadingCover: NSViewRepresentable {
    // MARK: - Variables

    let isLoading: Bool
    /// The Space whose list the cover lies on; another Space's starts afresh.
    let spaceID: UUID

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    // MARK: - Actions - Presentation

    func makeNSView(context: Context) -> BrowserPageLoadingCoverView {
        BrowserPageLoadingCoverView(sweep: .down)
    }

    func updateNSView(_ view: BrowserPageLoadingCoverView, context: Context) {
        // A pale pass, as over a loading page: faint over dark Space colours,
        // stronger over light ones, over no backdrop of its own and with no
        // progress to show.
        let shimmer = CrestBrandPalette.paper.opacity(colorScheme == .dark ? 0.065 : 0.5)
        let appearance = BrowserPageLoadingCoverView.Appearance(
            canvas: CGColor.clear,
            shimmer: shimmer.resolve(in: context.environment).cgColor,
            accent: CGColor.clear,
            reduceMotion: reduceMotion,
            reduceTransparency: reduceTransparency
        )
        view.present(isLoading ? .waiting : .painted, loadID: spaceID, appearance: appearance, progress: 0)
        // The shimmer speaks for the list while it runs; where the person's
        // settings still it, the list's own spinner speaks instead.
        view.setLoadingAccessibilityLabel(
            isLoading && appearance.allowsDissolve ? String(localized: "Loading…") : nil)
    }
}
