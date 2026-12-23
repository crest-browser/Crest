import SwiftUI

/// What a layout's button does in a window: its title and symbol now, whether
/// it can run, whether what it shows is showing, and running it. The button
/// runs its command as the menu bar and its keys do. The button's glyph and a
/// row's More menu both run it from here, so a folded button does what it
/// does in its cell.
@MainActor struct BrowserLayoutCommandAction {
    // MARK: - Variables

    let title: String
    let symbol: String
    let isEnabled: Bool
    /// Whether what the command shows is showing, which its button marks.
    let isOn: Bool
    let perform: () -> Void

    // MARK: - Initializers

    /// What the button that runs `command` does in the window `context` draws,
    /// where the window runs `commands`. What it opens in AppKit comes out of
    /// `origin`, the button on screen, or out of the page from a menu.
    init(
        command: BrowserCommand, context: BrowserLayoutPieceContext, commands: BrowserWindowCommands?,
        origin: BrowserLayoutAnchor? = nil
    ) {
        let part = BrowserLayoutPart(command)
        guard let actions = commands?.actions, part.offersMenuRow else {
            // A list or popover that stands beside its button has nothing to
            // run from a menu: the core keeps it off the More menu.
            self.init(title: String(localized: part.title), symbol: part.symbol, isEnabled: false) {}
            return
        }
        // Reload is named and drawn as the one of its two it runs now, Stop
        // while the page loads. Any other draws the button's symbol, which
        // points at the side it shows.
        let running = command == .reloadOrStop ? actions.reloadOrStopCommand : command
        self.init(
            title: actions.currentTitle(of: running),
            symbol: running == command ? context.plan.symbol(of: part) : running.symbol,
            isEnabled: actions.canPerform(running), isOn: actions.isOn(running) == true
        ) {
            // The share sheet comes out of the button where it stands.
            if command == .sharePage {
                actions.sharePage(from: origin?.view, edge: origin?.openingRectEdge ?? .minY)
            } else {
                actions.perform(running)
            }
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
