import SwiftUI

/// Where a settings page draws one of its sections: the view a search result
/// scrolls to. A section drawn twice on a page, as Appearance's groups are on
/// the page and again inside More Customization, has one anchor for each
/// copy.
struct BrowserSettingsSectionAnchor: Hashable, Sendable {
    // MARK: - Variables

    let section: SettingsSection

    /// Whether this is the copy drawn inside a page that folds into its
    /// parent's, as More Customization does into Appearance.
    let isFolded: Bool

    // MARK: - Static Variables

    /// The identity of a surface drawn as a row of another section rather
    /// than as a section of its own, which no search result opens. A scroll
    /// finds a view only by an `id` of the type it asks for, so a surface
    /// takes a plain anchor here rather than an optional one.
    static let unmarked = BrowserSettingsSectionAnchor(.lookAndFeelPreview, isFolded: true)

    // MARK: - Initializers

    init(_ section: SettingsSection, isFolded: Bool = false) {
        self.section = section
        self.isFolded = isFolded
    }

    /// Where `target` is drawn.
    init(_ target: SettingsSearchTarget) {
        self.init(target.section, isFolded: target.destination.foldsIntoParent)
    }
}

extension SettingsPageSection {
    /// Where the page draws this section, which also names it among the
    /// page's sections: a scroll finds a section in a list by the identity
    /// its `ForEach` gives it.
    var searchAnchor: BrowserSettingsSectionAnchor {
        BrowserSettingsSectionAnchor(section)
    }

    /// Where the page draws this section's copy inside a page that folds
    /// into its parent's.
    var foldedSearchAnchor: BrowserSettingsSectionAnchor {
        BrowserSettingsSectionAnchor(section, isFolded: true)
    }
}

extension View {
    /// Marks the section drawn here as `anchor`, so a search result can scroll
    /// to it and its page can tell once the list has made its rows. Apply it
    /// to the `Section` itself: a scroll can't find an `id` through an
    /// `if`, `else` or `switch` around the section.
    ///
    /// Only modifiers a form passes through to each row of a section are
    /// applied: anything that wraps a section, such as a background or a
    /// geometry reader, turns it into one plain row.
    func browserSettingsSection(_ anchor: BrowserSettingsSectionAnchor) -> some View {
        modifier(BrowserSettingsSectionMark(anchor: anchor))
    }

    /// Marks `section`, drawn once on its page, for search.
    func browserSettingsSection(_ section: SettingsSection) -> some View {
        browserSettingsSection(BrowserSettingsSectionAnchor(section))
    }

    /// Marks the section drawn here as the one a core page is drawing through
    /// a surface, which names it in the environment. A surface marks its own
    /// `Section`, inside any `if` that decides whether it draws one.
    func browserSettingsDrawnSection() -> some View {
        modifier(BrowserSettingsDrawnSectionMark())
    }
}

extension EnvironmentValues {
    /// The section a core page is drawing through a surface, for the surface
    /// to mark.
    @Entry var browserSettingsDrawnSection: BrowserSettingsSectionAnchor? = nil
}

/// Marks the section the environment names, where it names one.
private struct BrowserSettingsDrawnSectionMark: ViewModifier {
    @Environment(\.browserSettingsMadeSections) private var madeSections
    @Environment(\.browserSettingsDrawnSection) private var anchor

    func body(content: Content) -> some View {
        content
            .id(anchor ?? BrowserSettingsSectionAnchor.unmarked)
            .onAppear { if let anchor { madeSections?.rowAppeared(at: anchor) } }
            .onDisappear { if let anchor { madeSections?.rowDisappeared(at: anchor) } }
    }
}

/// Anchors a section for search and reports its rows as the list makes them.
/// Holds no state and applies nothing that wraps the section: a form keeps a
/// section a section only through `.id`, `.onAppear` and `.onDisappear`, and
/// turns it into one plain row, its heading centred, through anything else.
private struct BrowserSettingsSectionMark: ViewModifier {
    @Environment(\.browserSettingsMadeSections) private var madeSections
    let anchor: BrowserSettingsSectionAnchor

    func body(content: Content) -> some View {
        content
            .id(anchor)
            // A list makes rows only near the screen; a page steps toward a
            // section until its rows are made.
            .onAppear { madeSections?.rowAppeared(at: anchor) }
            .onDisappear { madeSections?.rowDisappeared(at: anchor) }
    }
}
