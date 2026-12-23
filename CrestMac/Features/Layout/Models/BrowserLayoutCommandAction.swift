import SwiftUI

/// What a layout's button does in a window: its title and symbol now, whether
/// it can run, whether what it shows is showing, and running it. The button
/// runs its command as the menu bar and its keys do. The button's glyph and a
/// row's More menu both run it from here, so a folded button does what it
/// does in its cell.
@MainActor struct BrowserLayoutCommandAction {
    // MARK: - Variables

    let title: String
    /// The title, with the keys the person runs the command by now.
    let help: String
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
        guard let commands else {
            // With no window to run it, the button only shows its command.
            let title = String(localized: part.title)
            self.init(title: title, help: title, symbol: part.symbol, isEnabled: false) {}
            return
        }
        // Reload is named and drawn as the one of its two it runs now, Stop
        // while the page loads. Any other draws the button's symbol, which
        // points at the side it shows.
        let actions = commands.actions
        let running = Self.running(command, in: actions)
        let title = actions.currentTitle(of: running)
        self.init(
            title: title, help: commands.help(for: running, titled: title),
            symbol: running == command ? context.plan.symbol(of: part) : running.symbol,
            isEnabled: Self.isReady(command, in: context, for: actions), isOn: actions.isOn(running) == true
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
        title: String, help: String, symbol: String, isEnabled: Bool = true, isOn: Bool = false,
        perform: @escaping () -> Void
    ) {
        self.title = title
        self.help = help
        self.symbol = symbol
        self.isEnabled = isEnabled
        self.isOn = isOn
        self.perform = perform
    }

    // MARK: - Actions - Availability

    /// The command a press of the button for `command` runs now: Stop while
    /// the page loads, for Reload.
    private static func running(_ command: BrowserCommand, in actions: BrowserCommandActions) -> BrowserCommand {
        command == .reloadOrStop ? actions.reloadOrStopCommand : command
    }

    /// Whether the button for `command` answers a press in the window
    /// `context` draws. The Extensions button lists them itself, without the
    /// page the command opens its list over, and Downloads needs the
    /// sidebar's place to open in.
    static func isReady(
        _ command: BrowserCommand, in context: BrowserLayoutPieceContext, for actions: BrowserCommandActions
    ) -> Bool {
        guard command != .listExtensions else { return context.listsExtensions }
        return actions.canPerform(running(command, in: actions))
            && (command != .showDownloads || context.model.showsUtilityPane(in: context.plan))
    }

    /// Whether the button for `command` can't run now but may in a moment,
    /// where one set to hide leaves its row. One the page's engine never runs
    /// stays, dimmed.
    static func waits(
        _ command: BrowserCommand, in context: BrowserLayoutPieceContext, for actions: BrowserCommandActions
    ) -> Bool {
        !isReady(command, in: context, for: actions) && actions.engineRuns(running(command, in: actions))
    }
}
