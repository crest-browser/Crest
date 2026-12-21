import SwiftUI

/// What a layout's button does in a window, as the core's command for it
/// says: its title and symbol now, whether it can run, whether what it shows
/// is showing, and running it. The button's glyph and a row's More menu both
/// run it from here, so a folded button does what it does in its cell.
@MainActor struct BrowserLayoutCommandAction {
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
        kind: LayoutPieceKind, command: BrowserLayoutCommand, context: BrowserLayoutPieceContext,
        commands: BrowserWindowCommands?, reduceMotion: Bool, origin: BrowserLayoutAnchor? = nil
    ) {
        let model = context.model
        let title = String(localized: kind.title)
        let port = BrowserSidebarNavigationPort(
            pages: model.pages, browser: model.browser, showHistory: { model.chrome.presentUtility(.history) })
        switch command {
        case .goBack:
            self.init(title: title, symbol: kind.symbol, isEnabled: port.canGoBack(), perform: port.goBack)
        case .goForward:
            self.init(title: title, symbol: kind.symbol, isEnabled: port.canGoForward(), perform: port.goForward)
        case .reloadOrStop:
            let isLoading = port.isLoading()
            self.init(
                title: isLoading ? String(localized: "Stop Loading") : title, symbol: isLoading ? "xmark" : kind.symbol,
                isEnabled: port.hasActivePage(), perform: port.reloadOrStop)
        case .toggleSidebar:
            let action = model.sidebarPresentation.sidebarToggleAction
            // The button points at the side it shows and hides.
            let symbol = context.plan.primary?.edge == .trailing ? kind.trailingSymbol ?? kind.symbol : kind.symbol
            self.init(title: String(localized: action.title), symbol: symbol, isEnabled: context.plan.primary != nil) {
                model.toggleSidebar(reduceMotion: reduceMotion)
            }
        case .showSiteControls, .listExtensions:
            // What these show stands beside their button, so they have
            // nothing to run from a menu, and the core keeps them off it.
            self.init(title: title, symbol: kind.symbol, isEnabled: false) {}
        case .openNewTab:
            self.init(title: title, symbol: kind.symbol, perform: model.openNewTab)
        case .toggleLibrary:
            let utility = context.sidebar.utilityPresentation
            self.init(title: title, symbol: kind.symbol, isOn: utility.surface != nil, perform: utility.toggleLibrary)
        case .showSpaceManager:
            self.init(
                title: ShortcutCommand.showSpaces.title(), symbol: kind.symbol,
                isEnabled: commands?.actions.canPerform(.showSpaces) == true
            ) { commands?.actions.perform(.showSpaces) }
        case .showDownloads:
            self.init(kind: kind, opening: .downloads, in: context)
        case .sharePage:
            self.init(title: title, symbol: kind.symbol, isEnabled: model.pages.activePage != nil) {
                model.pages.activePage?.sharePage(from: origin?.view, edge: origin?.openingRectEdge ?? .minY)
            }
        case .copyLink:
            self.init(title: title, symbol: kind.symbol, isEnabled: model.pages.activePage?.live.documentURL != nil) {
                guard model.pages.activePage?.copyPageLink() == true else { return }
                BrowserNoticeCenter.shared.post(.urlCopied)
            }
        case .showArchive:
            self.init(kind: kind, opening: .archive, in: context)
        case .showHistory:
            self.init(kind: kind, opening: .history, in: context)
        }
    }

    /// The button of `kind`, which opens the Library on `surface`, or
    /// closes it while that list shows.
    private init(kind: LayoutPieceKind, opening surface: BrowserUtilitySurface, in context: BrowserLayoutPieceContext) {
        let utility = context.sidebar.utilityPresentation
        let isOpen = utility.surface == surface
        self.init(
            title: String(localized: kind.title), symbol: kind.symbol, isEnabled: context.model.showsUtilityPane,
            isOn: isOpen
        ) {
            if isOpen { utility.dismiss(surface) } else { utility.present(surface) }
        }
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
