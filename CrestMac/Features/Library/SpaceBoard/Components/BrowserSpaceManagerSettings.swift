import SwiftUI

/// A Space's page of Settings beside its card in the Space manager, drawn by
/// Settings' own page on a card of its own. Everything the page does happens
/// here: another Space it opens takes the card's place, and a Sub-Space it
/// adds opens here to be named. Its appearance edits show on the Space's card
/// beside it as they show on the window's sidebar.
struct BrowserSpaceManagerSettings: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let space: SpaceModel

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var state: BrowserSpaceManagerState { model.spaceManager }
    /// The store the page edits through: in a temporary window, the profile's
    /// own, as its Settings tab edits.
    private var browser: BrowserStore { model.browser.profileSettingsBrowser }

    var body: some View {
        let openSpace = openSpace
        BrowserSettingsSpacePage(
            browser: browser, pages: model.pages, space: space, spaceAccess: model.spaceAccess,
            dataDeleter: browser.family.spaceDataDeleter ?? model.pages, tabState: state.settings,
            openSpace: openSpace, addSubSpace: BrowserSpaceBoardActions(model: model).addSubSpace(after:),
            close: { [state] in state.stopEditing() }
        )
        .id(space.id)
        .tint(CrestBrandTheme.accent)
        .environment(\.browserSettingsTabState, state.settings)
        .environment(\.browserSettingsIsTab, true)
        .environment(\.browserSettingsUsesLiveSidebar, !model.browser.isTemporaryWorkspace)
        .environment(\.browserSettingsOpenSpace, openSpace)
        .modifier(
            BrowserSidebarCardSurface(showsShadow: !reduceTransparency, showsBorder: false) { CrestBrandTheme.canvas }
        )
        .modifier(BrowserSpaceBoardWindowScheme())
    }

    // MARK: - Actions - Spaces

    /// Opens another Space's settings in the page's place, beside that
    /// Space's card.
    private var openSpace: BrowserSettingsOpenSpaceAction {
        BrowserSpaceBoardActions(model: model).openSpace
    }
}
