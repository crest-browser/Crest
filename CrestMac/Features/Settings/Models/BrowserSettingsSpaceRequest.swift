import Foundation

/// A request to show one page of a Space's settings, asking it for `intent`
/// on arrival.
struct BrowserSettingsSpaceRequest: BrowserSettingsRequest {
    // MARK: - Variables

    let tab: BrowserSpaceSettingsTab
    var intent: BrowserSettingsSpaceIntent = .none
    /// Where on the page a search result opens it.
    var target: BrowserSettingsTarget?

    // MARK: - Actions - Route

    @MainActor
    func apply(to tabState: BrowserSettingsTabState, spaceID: UUID?) {
        guard let spaceID else { return }
        tabState.showSpace(spaceID, tab: tab, intent: intent)
        tabState.requestedTarget = target
        // A search result opened here from another Space's tab stays the
        // chosen row, as it does when chosen in this tab.
        if let target { tabState.navigation.selection = .spaceSection(target, tab: tab, space: spaceID) }
    }
}
