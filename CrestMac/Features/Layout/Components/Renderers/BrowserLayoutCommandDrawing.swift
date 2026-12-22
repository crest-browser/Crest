import SwiftUI

/// Draws each of the core's layout commands as the button of its piece, one
/// method per command, so each command says what its button is and does, and
/// a command the core adds fails to compile until the Mac draws its button.
@MainActor protocol BrowserLayoutCommandDrawing {
    associatedtype GoBackButton: View
    associatedtype GoForwardButton: View
    associatedtype ReloadOrStopButton: View
    associatedtype ToggleSidebarButton: View
    associatedtype ShowSiteControlsButton: View
    associatedtype OpenNewTabButton: View
    associatedtype ToggleLibraryButton: View
    associatedtype ShowSpaceManagerButton: View
    associatedtype ShowDownloadsButton: View
    associatedtype SharePageButton: View
    associatedtype CopyLinkButton: View
    associatedtype ShowArchiveButton: View
    associatedtype ShowHistoryButton: View
    associatedtype ListExtensionsButton: View

    func goBack() -> GoBackButton
    func goForward() -> GoForwardButton
    func reloadOrStop() -> ReloadOrStopButton
    func toggleSidebar() -> ToggleSidebarButton
    func showSiteControls() -> ShowSiteControlsButton
    func openNewTab() -> OpenNewTabButton
    func toggleLibrary() -> ToggleLibraryButton
    func showSpaceManager() -> ShowSpaceManagerButton
    func showDownloads() -> ShowDownloadsButton
    func sharePage() -> SharePageButton
    func copyLink() -> CopyLinkButton
    func showArchive() -> ShowArchiveButton
    func showHistory() -> ShowHistoryButton
    func listExtensions() -> ListExtensionsButton
}

extension LayoutCommand {
    /// The button `drawer` draws for the command.
    @MainActor @ViewBuilder func button<Drawer: BrowserLayoutCommandDrawing>(drawnBy drawer: Drawer) -> some View {
        switch BrowserLayoutCommand(self) {
        case .goBack: drawer.goBack()
        case .goForward: drawer.goForward()
        case .reloadOrStop: drawer.reloadOrStop()
        case .toggleSidebar: drawer.toggleSidebar()
        case .showSiteControls: drawer.showSiteControls()
        case .openNewTab: drawer.openNewTab()
        case .toggleLibrary: drawer.toggleLibrary()
        case .showSpaceManager: drawer.showSpaceManager()
        case .showDownloads: drawer.showDownloads()
        case .sharePage: drawer.sharePage()
        case .copyLink: drawer.copyLink()
        case .showArchive: drawer.showArchive()
        case .showHistory: drawer.showHistory()
        case .listExtensions: drawer.listExtensions()
        }
    }
}
