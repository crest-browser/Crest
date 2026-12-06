import Foundation

/// One row of the Settings sidebar: a settings page, a section of one that a
/// search found, or a Space's page.
///
/// The item is the sidebar list's selection, so it stays one hashable value.
/// Each case says which row shows it, which page it shows and what choosing
/// it does.
enum BrowserSettingsSidebarItem: Hashable {
    case destination(BrowserSettingsDestination)
    /// A section a search found, which opens its page there.
    case section(SettingsSearchTarget)
    case space(UUID)

    // MARK: - Variables

    /// The row that shows the item. A page without a row selects the row it
    /// lives under; a section's result stays selected while its page shows.
    var row: BrowserSettingsSidebarItem {
        switch self {
        case .destination(let destination):
            .destination(destination.parent ?? destination)
        case .section, .space:
            self
        }
    }

    /// The page the item shows, which keeps its form while the selection
    /// moves between the sections of one page.
    var page: BrowserSettingsSidebarItem {
        switch self {
        case .section(let target):
            .destination(target.destination.drawingPage)
        case .destination, .space:
            self
        }
    }

    // MARK: - Actions - Selection

    /// Chooses the item from the sidebar: a page shows in `tabState`, a
    /// section's page shows opened at it, and a Space opens through
    /// `openSpace`.
    @MainActor
    func select(on tabState: BrowserSettingsTabState, openSpace: (UUID) -> Void) {
        switch self {
        case .destination:
            tabState.navigation.selection = self
            tabState.sectionRequest.cancel()
        case .section(let target):
            tabState.navigation.selection = self
            tabState.sectionRequest.open(target)
        case .space(let id):
            openSpace(id)
        }
    }

    /// Chooses the item again after a click on its row. The list leaves its
    /// selection alone when the row clicked is the one already chosen, so a
    /// section's result that has finished opening its page asks again here
    /// and the page scrolls back to it. A click that chose the row, or one
    /// while its page is still on its way to the section, adds nothing.
    @MainActor
    func reselect(on tabState: BrowserSettingsTabState) {
        guard case .section(let target) = self, tabState.navigation.selection == self,
            tabState.sectionRequest.target != target
        else { return }
        tabState.sectionRequest.open(target)
    }
}
