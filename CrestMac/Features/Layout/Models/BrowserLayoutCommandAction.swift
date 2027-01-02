import SwiftUI

/// What a layout's button does in a window: its title and symbol now, whether
/// it can run, whether what it shows is showing, and running it. The button
/// runs its command as the menu bar and its keys do. The button's glyph and a
/// row's More menu both run it from here, so a folded button does what it
/// does in its cell.
@MainActor struct BrowserLayoutCommandAction {
    // MARK: - Variables

    /// The command a press runs now, whose keys the button's tooltip shows,
    /// or nil with no window to run it.
    let command: BrowserCommand?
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
        guard let commands else {
            // With no window to run it, the button only shows its command.
            let title = String(localized: part.title)
            self.init(command: nil, title: title, symbol: part.symbol, isEnabled: false) {}
            return
        }
        let reading = commands.actions.reading(of: command)
        // A button that stands for several, such as Reload or Stop, is named
        // and drawn as the one it runs now. Any other draws the button's
        // symbol, which points at the side it shows.
        self.init(
            command: reading?.runs ?? command, title: reading?.menuTitle ?? String(localized: part.title),
            symbol: reading?.runs?.symbol ?? context.plan.symbol(of: part),
            isEnabled: Self.availability(command, reading: reading, in: context).canRun, isOn: reading?.isMarked == true
        ) {
            commands.actions.perform(command, from: origin)
        }
    }

    private init(
        command: BrowserCommand?, title: String, symbol: String, isEnabled: Bool = true, isOn: Bool = false,
        perform: @escaping () -> Void
    ) {
        self.command = command
        self.title = title
        self.symbol = symbol
        self.isEnabled = isEnabled
        self.isOn = isOn
        self.perform = perform
    }

    // MARK: - Actions - Availability

    /// The core supplies readiness. Only the window can say whether its
    /// native list or pane has somewhere to open.
    private static func availability(
        _ command: BrowserCommand, reading: CommandReading?, in context: BrowserLayoutPieceContext
    ) -> CommandAvailability {
        let view = command.button?.view
        let state = reading?.availability ?? .waiting
        if view?.listsExtensions == true {
            if context.listsExtensions { return .ready }
            return state.canRun ? .waiting : state
        }
        if state.canRun && view?.needsUtilityPane == true && !context.model.showsUtilityPane(in: context.plan) {
            return .waiting
        }
        return state
    }

    /// The same reading enables a button and decides whether it waits.
    static func availability(
        _ command: BrowserCommand, in context: BrowserLayoutPieceContext, for actions: BrowserCommandActions
    ) -> CommandAvailability {
        availability(command, reading: actions.reading(of: command), in: context)
    }
}
