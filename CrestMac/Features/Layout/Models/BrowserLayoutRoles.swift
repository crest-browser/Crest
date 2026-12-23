import SwiftUI

// The core's roles of a layout's pieces, and the commands its buttons run, as
// the Mac's views tell them apart: each member a case, reached through the
// core's visitor, so a member the core adds fails to compile until the Mac
// draws it.

/// A member of the core's `LayoutPieceRole`.
enum BrowserLayoutRole {
    case windowControls
    case command
    case navigation
    case addressField
    case pinnedTiles
    case pinnedCells
    case tabList
    case spaceSwitcher
    case spaceSelector
    case widgetDeck
    case emptyRoom

    // MARK: - Initializers

    @MainActor init(_ role: LayoutPieceRole) {
        self = role.visit(with: Visitor())
    }

    // MARK: - Actions - Paging

    /// How far the Spaces of a group show a piece of this role alike, which
    /// the pager holds still as it slides between them: what stands for the
    /// whole window, and the extensions a group pins together, always; its
    /// pinned tabs while it shares them; what shows one Space's own, never.
    var sharing: SpaceSidebarBands.Sharing {
        switch self {
        case .windowControls, .command, .navigation, .spaceSwitcher, .widgetDeck, .emptyRoom, .pinnedCells: .group
        case .pinnedTiles: .pins
        case .addressField, .tabList, .spaceSelector: .none
        }
    }

    // MARK: - Types

    private struct Visitor: LayoutPieceRoleVisitor {
        func windowControls() -> BrowserLayoutRole { .windowControls }
        func command() -> BrowserLayoutRole { .command }
        func navigation() -> BrowserLayoutRole { .navigation }
        func addressField() -> BrowserLayoutRole { .addressField }
        func pinnedTiles() -> BrowserLayoutRole { .pinnedTiles }
        func pinnedCells() -> BrowserLayoutRole { .pinnedCells }
        func tabList() -> BrowserLayoutRole { .tabList }
        func spaceSwitcher() -> BrowserLayoutRole { .spaceSwitcher }
        func spaceSelector() -> BrowserLayoutRole { .spaceSelector }
        func widgetDeck() -> BrowserLayoutRole { .widgetDeck }
        func emptyRoom() -> BrowserLayoutRole { .emptyRoom }
    }
}

/// A member of the core's `LayoutCommand`.
enum BrowserLayoutCommand {
    case goBack
    case goForward
    case reloadOrStop
    case toggleSidebar
    case showSiteControls
    case openNewTab
    case toggleLibrary
    case showSpaceManager
    case showDownloads
    case sharePage
    case copyLink
    case showArchive
    case showHistory
    case listExtensions

    // MARK: - Initializers

    @MainActor init(_ command: LayoutCommand) {
        self = command.visit(with: Visitor())
    }

    // MARK: - Types

    private struct Visitor: LayoutCommandVisitor {
        func goBack() -> BrowserLayoutCommand { .goBack }
        func goForward() -> BrowserLayoutCommand { .goForward }
        func reloadOrStop() -> BrowserLayoutCommand { .reloadOrStop }
        func toggleSidebar() -> BrowserLayoutCommand { .toggleSidebar }
        func showSiteControls() -> BrowserLayoutCommand { .showSiteControls }
        func openNewTab() -> BrowserLayoutCommand { .openNewTab }
        func toggleLibrary() -> BrowserLayoutCommand { .toggleLibrary }
        func showSpaceManager() -> BrowserLayoutCommand { .showSpaceManager }
        func showDownloads() -> BrowserLayoutCommand { .showDownloads }
        func sharePage() -> BrowserLayoutCommand { .sharePage }
        func copyLink() -> BrowserLayoutCommand { .copyLink }
        func showArchive() -> BrowserLayoutCommand { .showArchive }
        func showHistory() -> BrowserLayoutCommand { .showHistory }
        func listExtensions() -> BrowserLayoutCommand { .listExtensions }
    }
}
