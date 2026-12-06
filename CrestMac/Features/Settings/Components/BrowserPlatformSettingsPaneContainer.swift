import SwiftUI

/// The native macOS grouped form for a shared settings pane: one centred
/// column of rows.
///
/// On macOS 27 the form spans the whole page, as
/// ``BrowserSettingsPageWideColumn`` describes. On macOS 26 the form is the
/// column itself, placed by ``BrowserSettingsColumnLayout``.
struct BrowserPlatformSettingsPaneContainer<Content: View>: View {
    // MARK: - Static Variables

    /// How long past the alignment's own length the form is given to bring
    /// the section up before the request is let go.
    private static var alignmentSlack: Duration { .milliseconds(300) }

    // MARK: - Variables

    @Environment(\.browserSettingsTabState) private var tabState
    @Environment(\.browserSettingsScrollKey) private var scrollKey
    @Environment(\.browserSettingsColumnWidth) private var columnWidth
    @Environment(\.browserSettingsSectionRequest) private var sectionRequest
    @Environment(\.browserSettingsSpaceTab) private var spaceTab
    @State private var standaloneScroll = BrowserNativeScrollState()
    @State private var scrollTarget: BrowserSettingsSectionAnchor?
    @State private var madeSections = BrowserSettingsMadeSections()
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
        Group {
            if #available(macOS 27, *) {
                form
                    .modifier(BrowserSettingsPageWideColumn(columnWidth: shownColumnWidth))
            } else {
                BrowserSettingsColumnLayout(columnWidth: shownColumnWidth) {
                    form
                }
            }
        }
        .accessibilityIdentifier("settings-form-\(destination.name)")
    }

    private var form: some View {
        Form {
            content
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .browserNativeScrollState(
            tabState?.scroll(forKey: scrollKey ?? destination.name) ?? standaloneScroll,
            target: scrollTarget, isMade: madeSections.contains
        )
        .environment(\.browserSettingsMadeSections, madeSections)
        .task(id: sectionRequest?.revision) {
            await reveal()
        }
    }

    private var shownColumnWidth: CGFloat {
        columnWidth ?? BrowserSettingsLayout.formColumnWidth
    }

    // MARK: - Actions - Search results

    /// Scrolls to the section a search result or a route asked Settings to
    /// open. The Mac's grouped form draws no row backgrounds, so the section
    /// isn't marked; it arrives at the top of the page instead.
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
        // The form's scroll state steps toward the section until the form
        // has made its rows, then scrolls it to the top, once.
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
        // Let the scroll finish before letting go of the request, then let
        // the page keep its place as it would anywhere.
        try? await Task.sleep(for: .seconds(CrestMotion.scrollAlignmentTransition) + Self.alignmentSlack)
        guard !Task.isCancelled else { return abandon(anchor, revision: revision, in: sectionRequest) }
        scrollTarget = nil
        sectionRequest.finish(revision)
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
