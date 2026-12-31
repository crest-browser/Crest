import Foundation

/// The platform's side of the core's shortcut bindings.
///
/// The core owns the catalog, the person's choices, conflicts, which commands
/// this device offers, and what the numbered commands reach; the device store
/// keeps the choices. This store reads each offered command's live chord from
/// the read model and sends the person's changes as intents.
@MainActor
final class BrowserShortcutStore {
    // MARK: - Static Variables

    private static let log = DiagnosticLog.shortcuts

    // MARK: - Variables

    private let core: CrestCore

    /// Whether the person changed any shortcut, including one this device does
    /// not offer.
    var hasCustomizations: Bool {
        core.state.shortcutsAreCustomized
    }

    /// Every command this device offers, with its keys and how they behave.
    var bindings: [ShortcutBinding] { core.state.shortcutBindings }

    // MARK: - Initializers

    /// A store over `core`. It carries the choices an installed release kept
    /// under `crest.keyboard-shortcuts.v1`, `legacyOverrides`, into the core's
    /// device store once, and reads every offered command's chord.
    init(core: CrestCore, legacyOverrides: Data? = nil) {
        self.core = core
        do {
            try core.send(AdoptShortcuts(overrides: legacyOverrides))
        } catch {
            Self.log.error(
                "The core could not adopt the saved shortcuts: \(DiagnosticLog.describe(error))")
        }
    }

    /// A store over a memory-only core of its own, as previews and tests
    /// use, which keeps nothing.
    convenience init() {
        self.init(core: CrestCore())
    }

    // MARK: - Actions - Adoption

    /// Names, once, the shortcuts an earlier release saved with the symbol
    /// Shift types on a digit key by that digit, reading `digits` from the
    /// keyboard layout in use.
    func adoptShiftedDigits(_ digits: [ShiftedDigit]) {
        do {
            try core.send(AdoptShiftedDigitShortcuts(digits: digits))
        } catch {
            Self.log.error(
                "The core could not rename the saved shifted digits: \(DiagnosticLog.describe(error))")
        }
    }

    // MARK: - Actions - Reading direction

    /// Tells the core which way the interface reads, which says what stands
    /// where ← and → point.
    func report(_ direction: InterfaceLayoutDirection) {
        do {
            try core.send(ReportLayoutDirection(direction: direction))
        } catch {
            Self.log.error(
                "The core could not note the reading direction: \(DiagnosticLog.describe(error))")
        }
    }

    // MARK: - Actions - Bindings

    func shortcut(for command: BrowserCommand) -> BrowserShortcut? {
        core.state.shortcuts[command]?.keys.flatMap(BrowserShortcut.init(boundKeys:))
    }

    /// `command`'s keys now, as the platform writes them: none while it has
    /// none.
    func keyCaps(for command: BrowserCommand) -> [KeyCap] {
        core.state.shortcuts[command]?.caps ?? []
    }

    /// The keys the platform keeps for `fixed`, as it writes them: none where
    /// it keeps none, or once the person gave them to a command.
    func keyCaps(for fixed: FixedShortcut) -> [KeyCap] {
        core.state.fixedShortcuts.first { $0.shortcut == fixed }?.caps ?? []
    }

    /// Who answers `command`'s keys while a focused page uses them too.
    func preference(for command: BrowserCommand) -> ShortcutPreference {
        core.state.shortcuts[command]?.preference ?? command.defaultPreference
    }

    /// Whether `command` is bound to keys a focused text field edits with, so
    /// it takes them only when the field has nothing to do with them.
    func yieldsToTextEditing(_ command: BrowserCommand) -> Bool {
        core.state.shortcuts[command]?.yieldsToTextEditing == true
    }

    /// Whether holding `command`'s keys keeps running it.
    func repeatsWhileHeld(_ command: BrowserCommand) -> Bool {
        core.state.shortcuts[command]?.repeatsWhileHeld ?? command.repeatsWhileHeld
    }

    /// The other chords `command` answers to while it holds its default one.
    func alternates(for command: BrowserCommand) -> [BrowserShortcut] {
        core.state.shortcuts[command]?.alternates.compactMap { BrowserShortcut(boundKeys: $0.keys) } ?? []
    }

    /// The commands `shortcut` is a second chord of.
    func commands(alsoAnsweringTo shortcut: BrowserShortcut) -> [BrowserCommand] {
        let keys = shortcut.keys
        return core.state.shortcutBindings.filter { binding in binding.alternates.contains { $0.keys == keys } }
            .map(\.command)
    }

    func commands(assignedTo shortcut: BrowserShortcut) -> [BrowserCommand] {
        let keys = shortcut.keys
        return core.state.shortcutBindings.filter { $0.keys == keys }.map(\.command)
    }

    // MARK: - Actions - Settings

    func settings(_ query: ReadShortcutSettings) -> ShortcutSettingsList? {
        try? core.query(query)
    }

    func menuRows(for command: BrowserCommand) -> [MenuRow] {
        (try? core.query(ShortcutRowMenu(command: command)).rows) ?? []
    }

    /// Only the menu that made this choice reads its reply.
    func choose(_ choice: MenuChoice) -> ShortcutRowAnswered? {
        let context = CommandContext(windowID: nil, layoutDirection: .leftToRight, fromKeys: false)
        for change in send(ChooseMenuEntry(choice: choice, context: context, surface: nil)) {
            if let answer = change.menuReplied, answer.windowID == nil,
                case .shortcutRowAnswered(let row) = answer.reply
            {
                return row
            }
        }
        return nil
    }

    @discardableResult
    func send(_ intent: some Intent) -> [Change] {
        do {
            return try core.send(intent)
        } catch {
            Self.log.error(
                "The core refused \(String(describing: type(of: intent))): \(DiagnosticLog.describe(error))"
            )
            return []
        }
    }
}
