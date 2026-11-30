import SwiftUI

/// A folded part of a settings page: a header section that opens and closes
/// it, then the sections inside it while it's open.
///
/// The sections inside draw only the rows that live in `disclosure`, and
/// anchor apart from their copies on the page. A search result for one of
/// those rows opens the region on its way to the row, so a page gets that
/// for any part it folds away just by drawing it here.
struct BrowserSettingsDisclosureRegion<Header: View, Content: View>: View {
    // MARK: - Variables

    @Environment(\.browserSettingsOpeningTarget) private var opening
    @State private var isExpanded = false
    let disclosure: BrowserSettingsDisclosure
    /// The section the header draws as, which finds the region by its name.
    let section: BrowserSettingsSection
    let header: (Binding<Bool>) -> Header
    let content: Content

    // MARK: - Initializers

    init(
        _ disclosure: BrowserSettingsDisclosure,
        under section: BrowserSettingsSection,
        @ViewBuilder header: @escaping (Binding<Bool>) -> Header,
        @BrowserSettingsSectionsBuilder content: () -> Content
    ) {
        self.disclosure = disclosure
        self.section = section
        self.header = header
        self.content = content()
    }

    // MARK: - Actions - Drawing

    var body: some View {
        BrowserSettingsSectionSlot(section) {
            header($isExpanded)
        }
        // A result for a row folded in here opens the region on its way. A
        // list makes the header's row only near the screen, so the region
        // can't wait for it: it opens while the result is opening it, and
        // stays open once the rows it opened for are made.
        if isExpanded || isOpening {
            content
                .environment(\.browserSettingsRowFilter, .inside(disclosure))
                .onAppear {
                    if isOpening { isExpanded = true }
                }
        }
    }

    /// Whether a search result or route is opening the page at a row
    /// folded in here.
    private var isOpening: Bool {
        opening?.disclosure == disclosure
    }
}
