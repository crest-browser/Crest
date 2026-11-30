import SwiftUI

/// The native macOS grouped form for a shared settings pane: one centred
/// column of rows.
///
/// On macOS 27 the form spans the whole page, as
/// ``BrowserSettingsPageWideColumn`` describes. On macOS 26 the form is the
/// column itself, placed by ``BrowserSettingsColumnLayout``.
struct BrowserPlatformSettingsPaneContainer<Content: View>: View {
    // MARK: - Variables

    @Environment(\.browserSettingsTabState) private var tabState
    @Environment(\.browserSettingsScrollKey) private var scrollKey
    @Environment(\.browserSettingsColumnWidth) private var columnWidth
    @Environment(\.browserSettingsSectionOwner) private var sections
    @State private var standaloneScroll = BrowserNativeScrollState()
    @State private var scrollTarget: BrowserSettingsTarget?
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
            target: scrollTarget?.anchor, isMade: madeSections.contains(named:)
        )
        .environment(\.browserSettingsMadeSections, madeSections)
        // A folded part of the page opens for a target inside it.
        .environment(\.browserSettingsOpeningTarget, tabState?.requestedTarget)
        .task(id: tabState?.requestedTarget) {
            await reveal(tabState?.requestedTarget)
        }
    }

    private var shownColumnWidth: CGFloat {
        columnWidth ?? BrowserSettingsLayout.formColumnWidth
    }

    // MARK: - Actions - Search results

    /// Scrolls to the section a search result or a route asked this page
    /// for. The Mac's grouped form draws no row backgrounds, so the section
    /// isn't marked; it arrives at the top of the page instead.
    private func reveal(_ target: BrowserSettingsTarget?) async {
        guard let tabState, let target, sections?.contains(target.section) ?? false else {
            // No section to open at on this page: the page stays where it is.
            scrollTarget = nil
            return
        }
        // The form's scroll state steps toward the section until the form
        // has made its rows, then scrolls it to the top, once.
        scrollTarget = target
        let request = tabState.requestRevision
        try? await Task.sleep(for: CrestMotion.searchMatchSettle)
        let arrived = await madeSections.arrival(of: target)
        guard !Task.isCancelled else { return abandon(target, request: request, in: tabState) }
        // A result for a section the page never draws would open the page
        // and wait for nothing: its section needs an `isShown`, or is status
        // that belongs in a `BrowserSettingsPaneNote`.
        assert(arrived, "Settings opened \(destination.name) at \(target.anchor), which the page didn't draw")
        // Let the scroll finish before clearing the request, which restarts
        // this task, then let the page keep its place as it would anywhere.
        try? await Task.sleep(for: .seconds(CrestMotion.scrollAlignmentTransition))
        guard !Task.isCancelled else { return abandon(target, request: request, in: tabState) }
        scrollTarget = nil
        tabState.requestedTarget = nil
    }

    /// Lets go of a reveal cut short. A request no one has made since was
    /// cut short by the page going away, so it's cleared and can't scroll the
    /// page the next time it opens. A newer one is left to run, even for the
    /// same section, as when the same result is chosen under another Space.
    private func abandon(
        _ target: BrowserSettingsTarget, request: Int, in tabState: BrowserSettingsTabState
    ) {
        if scrollTarget == target { scrollTarget = nil }
        if tabState.requestRevision == request { tabState.requestedTarget = nil }
    }
}
