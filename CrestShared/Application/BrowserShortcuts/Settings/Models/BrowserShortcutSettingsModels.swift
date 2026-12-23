struct BrowserShortcutCommandGroup: Equatable, Identifiable, Sendable {
    let section: CommandSection
    let commands: [BrowserCommand]

    var id: CommandSection { section }
}

struct BrowserShortcutPendingConflict: Equatable, Sendable {
    let command: BrowserCommand
    let shortcut: BrowserShortcut
    let conflictingCommands: [BrowserCommand]
    /// Whether `shortcut` is the default `command` is being put back on,
    /// rather than keys the person recorded for it.
    var resetsCommand = false
}

enum BrowserShortcutValidationIssue: Equatable, Sendable {
    case invalidShortcut
    case reservedByCrest(
        shortcut: BrowserShortcut,
        holder: FixedShortcut
    )
}
