import SwiftUI

/// The native mobile form container for a shared settings pane. The
/// navigation bar carries the page's name in both layouts.
struct BrowserPlatformSettingsPaneContainer<Content: View>: View {
    // MARK: - Static Variables

    /// How long past the alignment's own length the form is given to settle
    /// before its heading is lifted into view.
    private static var alignmentSlack: Duration { .milliseconds(80) }

    // MARK: - Variables

    @Environment(\.browserSettingsSectionRequest) private var sectionRequest
    @Environment(\.browserSettingsSpaceTab) private var spaceTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrollTarget: BrowserSettingsSectionAnchor?
    @State private var madeSections = BrowserSettingsMadeSections()
    /// The form starts at its top each time it opens, as it always has; this
    /// only carries a search result's scroll.
    @State private var scroll = BrowserNativeScrollState()
    @State private var headingReveal = BrowserSettingsFormHeadingReveal()
    let destination: BrowserSettingsDestination
    @ViewBuilder let content: Content

    // MARK: - Initializers

    init(
        destination: BrowserSettingsDestination,
        @ViewBuilder content: () -> Content
    ) {
        self.destination = destination
        self.content = content()
    }

    // MARK: - Actions - Drawing

    var body: some View {
        Form {
            content
        }
        .browserNativeScrollState(scroll, target: scrollTarget, isMade: madeSections.contains)
        .browserSettingsFormHeadingReveal(headingReveal)
        .environment(\.browserSettingsMadeSections, madeSections)
        .task(id: sectionRequest?.revision) {
            await reveal()
        }
        .accessibilityIdentifier(BrowserMobileAccessibilityID.settingsForm(destination))
    }

    // MARK: - Actions - Search results

    /// Scrolls to the section a search result opened this page at, as the
    /// Mac does: the section arrives just below the navigation bar, unmarked.
    private func reveal() async {
        guard let sectionRequest, let target = sectionRequest.target,
            target.isDrawn(by: destination, on: spaceTab)
        else {
            // No section of this page to open at: the page stays where it is.
            scrollTarget = nil
            return
        }
        let revision = sectionRequest.revision
        let anchor = BrowserSettingsSectionAnchor(target)
        // The form's scroll state scrolls the section's first row to the
        // top; its heading is then brought out from under the bar.
        scrollTarget = anchor
        try? await Task.sleep(for: CrestMotion.searchMatchSettle)
        // Cut short before it moved anything, as when the page swaps the part
        // it shows for the one that draws the section: the request is left
        // for the part that does.
        guard !Task.isCancelled else {
            if scrollTarget == anchor { scrollTarget = nil }
            return
        }
        let arrived = await madeSections.arrival(of: anchor) {
            sectionRequest.revision != revision || sectionRequest.target == nil
        }
        guard !Task.isCancelled else { return abandon(anchor, revision: revision, in: sectionRequest) }
        // The page answered the request itself, as one that opens whole at
        // its top or shows a locked Space's way in instead of the section.
        guard sectionRequest.revision == revision, sectionRequest.target != nil else {
            scrollTarget = nil
            return
        }
        // A result for a section the page never draws opens the page and
        // waits for nothing: the section needs a presence rule saying when
        // the page draws it.
        assert(arrived, "Settings opened \(destination.name) at \(target.section.name), which the page didn't draw")
        // Let the scroll finish, then lift the heading into view before
        // letting go of the request; the page then keeps its place as it
        // would anywhere.
        try? await Task.sleep(for: .seconds(CrestMotion.scrollAlignmentTransition) + Self.alignmentSlack)
        guard !Task.isCancelled else { return abandon(anchor, revision: revision, in: sectionRequest) }
        scrollTarget = nil
        sectionRequest.finish(revision)
        // Letting go of the request restarts this task, and SwiftUI settles
        // its own scroll as the page redraws; the heading is lifted after
        // both, where neither puts the form back.
        let headingReveal = headingReveal
        let reduceMotion = reduceMotion
        Task { @MainActor in
            try? await Task.sleep(for: Self.alignmentSlack)
            headingReveal.revealHeadingAtTop(reduceMotion: reduceMotion)
        }
    }

    /// Lets go of a reveal cut short. A request no one has made since was
    /// cut short by the page going away, so it's finished and can't scroll
    /// the page the next time it opens; a newer one is left to run.
    private func abandon(
        _ anchor: BrowserSettingsSectionAnchor, revision: Int, in request: BrowserSettingsSectionRequest
    ) {
        if scrollTarget == anchor { scrollTarget = nil }
        request.finish(revision)
    }
}
