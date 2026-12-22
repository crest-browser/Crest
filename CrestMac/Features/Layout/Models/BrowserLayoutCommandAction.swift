import SwiftUI

/// What a layout's button does in a window, as the core's command for it
/// says: its title and symbol now, whether it can run, whether what it shows
/// is showing, and running it. A button the menu bar has a command for runs
/// that command, as the menu bar and its keys do. The button's glyph and a
/// row's More menu both run it from here, so a folded button does what it
/// does in its cell.
@MainActor struct BrowserLayoutCommandAction {
    // MARK: - Types

    /// What each of the core's commands does in a window, one method per
    /// command, so a command the core adds fails to compile until the Mac
    /// runs it.
    private struct Running: LayoutCommandVisitor {
        // MARK: - Variables

        let kind: LayoutPieceKind
        let command: LayoutCommand
        let context: BrowserLayoutPieceContext
        let actions: BrowserCommandActions?
        let origin: BrowserLayoutAnchor?

        // MARK: - Actions - Commands

        func goBack() -> BrowserLayoutCommandAction { asTheMenuBarRunsIt }

        func goForward() -> BrowserLayoutCommandAction { asTheMenuBarRunsIt }

        func reloadOrStop() -> BrowserLayoutCommandAction { asTheMenuBarRunsIt }

        func toggleSidebar() -> BrowserLayoutCommandAction { asTheMenuBarRunsIt }

        func showSiteControls() -> BrowserLayoutCommandAction { standingBeside }

        func openNewTab() -> BrowserLayoutCommandAction { asTheMenuBarRunsIt }

        /// Opens the Library, or closes it, as the sidebar's button does: the
        /// menu bar has no command for it.
        func toggleLibrary() -> BrowserLayoutCommandAction {
            let utility = context.sidebar.utilityPresentation
            return .init(
                title: String(localized: kind.title), symbol: kind.symbol, isOn: utility.surface != nil,
                perform: utility.toggleLibrary)
        }

        func showSpaceManager() -> BrowserLayoutCommandAction { asTheMenuBarRunsIt }

        func showDownloads() -> BrowserLayoutCommandAction { asTheMenuBarRunsIt }

        /// Share as the menu bar runs it, its sheet coming out of the button
        /// where it stands, or out of the page from a menu.
        func sharePage() -> BrowserLayoutCommandAction {
            let shares = asTheMenuBarRunsIt
            guard let actions else { return shares }
            let origin = origin
            return .init(title: shares.title, symbol: shares.symbol, isEnabled: shares.isEnabled) {
                actions.sharePage(from: origin?.view, edge: origin?.openingRectEdge ?? .minY)
            }
        }

        func copyLink() -> BrowserLayoutCommandAction { asTheMenuBarRunsIt }

        func showArchive() -> BrowserLayoutCommandAction { asTheMenuBarRunsIt }

        func showHistory() -> BrowserLayoutCommandAction { asTheMenuBarRunsIt }

        func listExtensions() -> BrowserLayoutCommandAction { standingBeside }

        // MARK: - Actions - Support

        /// The menu bar's command for the button, as the menu bar runs and
        /// names it in this window: the one it runs instead while that can
        /// run, such as Stop Loading while the page loads, drawn with that
        /// command's symbol, and otherwise its own, drawn with the button's,
        /// which points at the side it shows.
        private var asTheMenuBarRunsIt: BrowserLayoutCommandAction {
            let instead = command.whileLoading.flatMap { instead in actions?.canPerform(instead) == true ? instead : nil
            }
            guard let actions, let shortcut = instead ?? command.shortcut else { return standingBeside }
            return .init(
                title: actions.currentTitle(of: shortcut), symbol: instead?.symbol ?? context.plan.symbol(of: kind),
                isEnabled: actions.canPerform(shortcut), isOn: actions.isOn(shortcut) == true
            ) { actions.perform(shortcut) }
        }

        /// A command whose list or popover stands beside its button, which
        /// has nothing to run from a menu: the core keeps it off the More
        /// menu.
        private var standingBeside: BrowserLayoutCommandAction {
            .init(title: String(localized: kind.title), symbol: kind.symbol, isEnabled: false) {}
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
    /// `context` draws, where the window runs `commands`. What it opens in
    /// AppKit comes out of `origin`, the button on screen, or out of the
    /// page from a menu.
    init(
        kind: LayoutPieceKind, command: LayoutCommand, context: BrowserLayoutPieceContext,
        commands: BrowserWindowCommands?, origin: BrowserLayoutAnchor? = nil
    ) {
        self = command.visit(
            with: Running(kind: kind, command: command, context: context, actions: commands?.actions, origin: origin))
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
