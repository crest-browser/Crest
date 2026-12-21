import SwiftUI

/// What a layout's button does in a window, as the core's command for it
/// says: its title and symbol now, whether it can run, whether what it shows
/// is showing, and running it. The button's glyph and a row's More menu both
/// run it from here, so a folded button does what it does in its cell.
@MainActor struct BrowserLayoutCommandAction {
    // MARK: - Types

    /// What each of the core's commands does in a window, one method per
    /// command, so a command the core adds fails to compile until the Mac
    /// runs it.
    private struct Running: LayoutCommandVisitor {
        // MARK: - Variables

        let kind: LayoutPieceKind
        let context: BrowserLayoutPieceContext
        let commands: BrowserWindowCommands?
        let reduceMotion: Bool
        let origin: BrowserLayoutAnchor?

        private var model: BrowserRootModel { context.model }
        private var title: String { String(localized: kind.title) }

        private var port: BrowserSidebarNavigationPort {
            BrowserSidebarNavigationPort(
                pages: model.pages, browser: model.browser, showHistory: { model.chrome.presentUtility(.history) })
        }

        // MARK: - Actions - Commands

        func goBack() -> BrowserLayoutCommandAction {
            let port = port
            return .init(title: title, symbol: kind.symbol, isEnabled: port.canGoBack(), perform: port.goBack)
        }

        func goForward() -> BrowserLayoutCommandAction {
            let port = port
            return .init(title: title, symbol: kind.symbol, isEnabled: port.canGoForward(), perform: port.goForward)
        }

        /// Reload, or the core's Stop Loading while the page loads.
        func reloadOrStop() -> BrowserLayoutCommandAction {
            let port = port
            let stop = ShortcutCommand.stopLoading
            let isLoading = port.isLoading()
            return .init(
                title: isLoading ? stop.title() : title, symbol: isLoading ? stop.symbol : kind.symbol,
                isEnabled: port.hasActivePage(), perform: port.reloadOrStop)
        }

        /// Shows or hides the side the window shows its Space in, pointing
        /// at that side.
        func toggleSidebar() -> BrowserLayoutCommandAction {
            let action = model.sidebarPresentation.sidebarToggleAction
            let model = model
            let reduceMotion = reduceMotion
            return .init(
                title: String(localized: action.title), symbol: context.plan.symbol(of: kind),
                isEnabled: context.plan.primary != nil
            ) { model.toggleSidebar(reduceMotion: reduceMotion) }
        }

        func showSiteControls() -> BrowserLayoutCommandAction { standingBeside }

        func openNewTab() -> BrowserLayoutCommandAction {
            .init(title: title, symbol: kind.symbol, perform: model.openNewTab)
        }

        func toggleLibrary() -> BrowserLayoutCommandAction {
            let utility = context.sidebar.utilityPresentation
            return .init(title: title, symbol: kind.symbol, isOn: utility.surface != nil, perform: utility.toggleLibrary)
        }

        func showSpaceManager() -> BrowserLayoutCommandAction {
            let commands = commands
            return .init(
                title: ShortcutCommand.showSpaces.title(), symbol: kind.symbol,
                isEnabled: commands?.actions.canPerform(.showSpaces) == true
            ) { commands?.actions.perform(.showSpaces) }
        }

        func showDownloads() -> BrowserLayoutCommandAction { opening(.downloads) }

        /// Shares the shown page, its sheet coming out of the button where
        /// it stands, or out of the page from a menu.
        func sharePage() -> BrowserLayoutCommandAction {
            let pages = model.pages
            let origin = origin
            return .init(title: title, symbol: kind.symbol, isEnabled: pages.activePage != nil) {
                pages.activePage?.sharePage(from: origin?.view, edge: origin?.openingRectEdge ?? .minY)
            }
        }

        func copyLink() -> BrowserLayoutCommandAction {
            let pages = model.pages
            return .init(title: title, symbol: kind.symbol, isEnabled: pages.activePage?.live.documentURL != nil) {
                guard pages.activePage?.copyPageLink() == true else { return }
                BrowserNoticeCenter.shared.post(.urlCopied)
            }
        }

        func showArchive() -> BrowserLayoutCommandAction { opening(.archive) }

        func showHistory() -> BrowserLayoutCommandAction { opening(.history) }

        func listExtensions() -> BrowserLayoutCommandAction { standingBeside }

        // MARK: - Actions - Support

        /// A command whose list or popover stands beside its button, which
        /// has nothing to run from a menu: the core keeps it off the More
        /// menu.
        private var standingBeside: BrowserLayoutCommandAction {
            .init(title: title, symbol: kind.symbol, isEnabled: false) {}
        }

        /// Opens the Library on `surface`, or closes it while that list
        /// shows.
        private func opening(_ surface: BrowserUtilitySurface) -> BrowserLayoutCommandAction {
            let utility = context.sidebar.utilityPresentation
            let isOpen = utility.surface == surface
            return .init(title: title, symbol: kind.symbol, isEnabled: model.showsUtilityPane, isOn: isOpen) {
                if isOpen { utility.dismiss(surface) } else { utility.present(surface) }
            }
        }
    }

    // MARK: - Variables

    let title: String
    let symbol: String
    let isEnabled: Bool
    /// Whether what the command shows is showing, which its button marks.
    let isOn: Bool
    let perform: () -> Void

    // MARK: - Initializers

    /// What the button of `kind`, which runs `command`, does in the window
    /// `context` draws, where the window runs `commands` and the person
    /// may ask for `reduceMotion`. What it opens in AppKit comes out of
    /// `origin`, the button on screen, or out of the page from a menu.
    init(
        kind: LayoutPieceKind, command: LayoutCommand, context: BrowserLayoutPieceContext,
        commands: BrowserWindowCommands?, reduceMotion: Bool, origin: BrowserLayoutAnchor? = nil
    ) {
        self = command.visit(
            with: Running(kind: kind, context: context, commands: commands, reduceMotion: reduceMotion, origin: origin))
    }

    private init(
        title: String, symbol: String, isEnabled: Bool = true, isOn: Bool = false, perform: @escaping () -> Void
    ) {
        self.title = title
        self.symbol = symbol
        self.isEnabled = isEnabled
        self.isOn = isOn
        self.perform = perform
    }
}
