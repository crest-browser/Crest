import SwiftUI

/// The native mobile form container for a shared settings pane. The
/// navigation bar carries the page's name in both layouts.
struct BrowserPlatformSettingsPaneContainer<Content: View>: View {
    // MARK: - Static Variables

    /// How long past the alignment's own length the form is given to settle
    /// before its heading is lifted into view.
    private static var alignmentSlack: Duration { .milliseconds(80) }

    // MARK: - Variables

    @Environment(\.browserSettingsTargetRequest) private var request
    @Environment(\.browserSettingsSectionOwner) private var sections
    @State private var scrollTarget: BrowserSettingsTarget?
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
        .browserNativeScrollState(scroll, target: scrollTarget?.anchor, isMade: madeSections.contains(named:))
        .browserSettingsFormHeadingReveal(headingReveal)
        .environment(\.browserSettingsMadeSections, madeSections)
        // A folded part of the page opens for a target inside it.
        .environment(\.browserSettingsOpeningTarget, request?.wrappedValue)
        .task(id: request?.wrappedValue) {
            await reveal(request?.wrappedValue)
        }
        .accessibilityIdentifier(BrowserMobileAccessibilityID.settingsForm(destination))
    }

    // MARK: - Actions - Search results

    /// Scrolls to the section a section row opened this page for, as the Mac
    /// does: the section arrives just below the navigation bar, unmarked.
    private func reveal(_ target: BrowserSettingsTarget?) async {
        guard let request, let target, sections?.contains(target.section) ?? false else {
            // No section to open at, such as after a page row: the page stays
            // where it opened.
            scrollTarget = nil
            return
        }
        // The form's scroll state scrolls the section's first row to the
        // top; its heading is then brought out from under the bar.
        scrollTarget = target
        try? await Task.sleep(for: CrestMotion.searchMatchSettle)
        let arrived = await madeSections.arrival(of: target)
        guard !Task.isCancelled else { return abandon(target, request: request) }
        // A result for a section the page never draws would open the page
        // and wait for nothing: its section needs an `isShown`, or is status
        // that belongs in a `BrowserSettingsPaneNote`.
        assert(arrived, "Settings opened \(destination.name) at \(target.anchor), which the page didn't draw")
        // Let the scroll finish, then lift the heading into view before
        // clearing the request, which restarts this task; the page then
        // keeps its place as it would anywhere.
        try? await Task.sleep(for: .seconds(CrestMotion.scrollAlignmentTransition) + Self.alignmentSlack)
        guard !Task.isCancelled else { return abandon(target, request: request) }
        scrollTarget = nil
        request.wrappedValue = nil
        // Clearing the request restarts this task, and SwiftUI settles its
        // own scroll as the page redraws; the heading is lifted after both,
        // where neither puts the form back.
        let headingReveal = headingReveal
        Task { @MainActor in
            try? await Task.sleep(for: Self.alignmentSlack)
            headingReveal.revealHeadingAtTop()
        }
    }

    /// Lets go of a reveal cut short. A request that still names `target`
    /// was cut short by the page going away, so it's cleared and can't scroll
    /// the page the next time it opens; a newer request is left to run.
    private func abandon(_ target: BrowserSettingsTarget, request: Binding<BrowserSettingsTarget?>) {
        if scrollTarget == target { scrollTarget = nil }
        if request.wrappedValue == target { request.wrappedValue = nil }
    }
}
