import Foundation

/// One row of the Settings sidebar: a settings page, a Space's page, or, while
/// searching, a section of either that the search matched.
///
/// The item is the sidebar list's selection, so it stays one hashable value.
/// Each case says which row shows it, which page it shows and what choosing
/// it does. A chosen section row stays selected while its page shows, opened
/// at the section, so the arrow keys carry on from it to the next result.
enum BrowserSettingsSidebarItem: Hashable {
    case destination(BrowserSettingsDestination)
    case space(UUID)
    /// A section of a settings page, listed under it while searching.
    case section(BrowserSettingsTarget, of: BrowserSettingsDestination)
    /// A section of one Space's page, listed under the Space while searching.
    case spaceSection(BrowserSettingsTarget, tab: BrowserSpaceSettingsTab, space: UUID)

    // MARK: - Variables

    /// The row that shows the item. A page without a row selects the row it
    /// lives under.
    var row: BrowserSettingsSidebarItem {
        switch self {
        case .destination(let destination):
            .destination(BrowserPlatformSettingsDestinationCatalog.parent(of: destination) ?? destination)
        case .space, .section, .spaceSection:
            self
        }
    }

    /// The item whose page shows while this one is selected: a section's
    /// page, or the item itself. It is the shown page's identity, so moving
    /// between the sections of one page keeps the page and its scroll.
    var page: BrowserSettingsSidebarItem {
        switch self {
        case .destination, .space: self
        case .section(_, let destination): .destination(destination)
        case .spaceSection(_, _, let id): .space(id)
        }
    }

    // MARK: - Actions - Selection

    /// Where choosing the item opens its page: a section row's own section.
    /// A page or Space row opens its page as it always does.
    var target: BrowserSettingsTarget? {
        switch self {
        case .section(let target, _), .spaceSection(let target, _, _): target
        case .destination, .space: nil
        }
    }

    /// Chooses the item from the sidebar: a page or section shows in
    /// `tabState`; a Space opens through `openSpace`, on the page given or the
    /// one it last showed.
    @MainActor
    func select(on tabState: BrowserSettingsTabState, openSpace: (UUID, BrowserSpaceSettingsTab?) -> Void) {
        switch self {
        case .destination, .section:
            tabState.navigation.selection = self
        case .space(let id):
            // Arranging drags rows; a press that starts a drag isn't a choice.
            guard !tabState.isArrangingSpaces else { return }
            openSpace(id, nil)
        case .spaceSection(_, let tab, let id):
            openSpace(id, tab)
            // Where the Space's page opened in this tab, its section row
            // stays chosen; where it opened in the Space's own Settings tab,
            // this tab's selection is left as it was.
            if tabState.navigation.selection == page { tabState.navigation.selection = self }
        }
    }
}
