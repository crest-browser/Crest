import Foundation

/// A request to show one page of a Space's settings, asking it for `intent`
/// on arrival.
struct BrowserSettingsSpaceRequest: BrowserSettingsRequest {
    // MARK: - Variables

    let tab: BrowserSpaceSettingsTab
    var intent: BrowserSettingsSpaceIntent = .none
    /// The Space whose page to show when it is not the Space whose Settings
    /// tab takes the request, as when the Space manager opens another Space's
    /// page in the Settings tab of the Space the window shows.
    var pageSpaceID: UUID?

    // MARK: - Actions - Route

    @MainActor
    func apply(to tabState: BrowserSettingsTabState, spaceID: UUID?, catalog: SettingsCatalogAnswer) {
        guard let spaceID = pageSpaceID ?? spaceID else { return }
        tabState.showSpace(spaceID, tab: catalog.available(tab), intent: intent)
    }
}
