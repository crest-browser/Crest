import SwiftUI

/// Draws one section of a settings page under the ``BrowserSettingsSection``
/// that finds it from search.
///
/// ``BrowserSettingsPane`` takes nothing but slots, so a section can't reach a
/// page without naming the words that find it. The slot draws its content as
/// it comes and anchors it for a search result to scroll to. A section drawn
/// both on the page and inside a ``BrowserSettingsDisclosureRegion`` anchors
/// each copy apart, so a result can open either.
struct BrowserSettingsSectionSlot<Content: View>: View {
    // MARK: - Variables

    @Environment(\.browserSettingsSectionOwner) private var owner
    @Environment(\.browserSettingsMadeSections) private var madeSections
    @Environment(\.browserSettingsRowFilter) private var filter
    let section: BrowserSettingsSection
    @ViewBuilder let content: Content

    // MARK: - Initializers

    init(_ section: BrowserSettingsSection, @ViewBuilder content: () -> Content) {
        self.section = section
        self.content = content()
    }

    // MARK: - Actions - Drawing

    /// The content with only modifiers a form passes through to each row of
    /// its sections. Anything that wraps the content, such as a background or
    /// a geometry reader, turns a section into one plain row, which loses its
    /// card and lays its heading out like a row's content.
    var body: some View {
        // A section drawn on a page that doesn't list it would be missing
        // from that page's search.
        assert(
            owner?.contains(section) ?? true,
            "Settings section \(section.name) is drawn on a page that doesn't list it")
        let anchor = BrowserSettingsTarget.anchor(of: section, in: filter.disclosure)
        return
            content
            .id(anchor)
            // Rows inside check that this section lists them.
            .environment(\.browserSettingsDrawnSection, section)
            // A list makes rows only near the screen; the page steps toward a
            // section until its rows are made.
            .onAppear { madeSections?.rowAppeared(at: anchor) }
            .onDisappear { madeSections?.rowDisappeared(at: anchor) }
    }
}

/// A run of settings sections built like a page's, for a part of a page that
/// is drawn in more than one place or behind a condition of its own.
struct BrowserSettingsSectionList<Content: View>: View {
    let content: Content

    init(@BrowserSettingsSectionsBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
    }
}

/// What a settings page says about itself rather than a setting it offers:
/// a locked Space's way in, an error, a sync conflict, a note on sharing, the
/// switch between a page's kinds. It never holds a setting, which belongs in
/// a ``BrowserSettingsSectionSlot`` so search can find it.
struct BrowserSettingsPaneNote<Content: View>: View {
    @ViewBuilder let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
    }
}

private struct BrowserSettingsSectionOwnerKey: EnvironmentKey {
    static let defaultValue: [BrowserSettingsSection]? = nil
}

private struct BrowserSettingsMadeSectionsKey: EnvironmentKey {
    static let defaultValue: BrowserSettingsMadeSections? = nil
}

private struct BrowserSettingsTargetRequestKey: EnvironmentKey {
    static let defaultValue: Binding<BrowserSettingsTarget?>? = nil
}

extension EnvironmentValues {
    /// The sections of the page being drawn: its destination's, or those of
    /// the Space page that shows a destination's pane for one Space.
    var browserSettingsSectionOwner: [BrowserSettingsSection]? {
        get { self[BrowserSettingsSectionOwnerKey.self] }
        set { self[BrowserSettingsSectionOwnerKey.self] = newValue }
    }

    /// Where the page's slots report the rows its list has made.
    var browserSettingsMadeSections: BrowserSettingsMadeSections? {
        get { self[BrowserSettingsMadeSectionsKey.self] }
        set { self[BrowserSettingsMadeSectionsKey.self] = newValue }
    }

    /// Where a touch shell's search result asks the page it opens to scroll
    /// to, which the page clears once it gets there. The Mac keeps its
    /// request on its Settings tab instead.
    var browserSettingsTargetRequest: Binding<BrowserSettingsTarget?>? {
        get { self[BrowserSettingsTargetRequestKey.self] }
        set { self[BrowserSettingsTargetRequestKey.self] = newValue }
    }

    /// Where a search result or route is opening the page being drawn, while
    /// it is on its way: a folded part of the page opens for it, and a page
    /// that shows one of its kinds at a time shows the kind that draws it.
    @Entry var browserSettingsOpeningTarget: BrowserSettingsTarget? = nil
}
