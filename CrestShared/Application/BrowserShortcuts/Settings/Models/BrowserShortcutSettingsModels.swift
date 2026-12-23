struct BrowserShortcutCommandGroup: Equatable, Identifiable, Sendable {
    let section: CommandSection
    let commands: [BrowserCommand]

    var id: CommandSection { section }
}

struct BrowserShortcutPendingConflict: Equatable, Sendable {
    let command: BrowserCommand
    let shortcut: BrowserShortcut
    let conflictingCommands: [BrowserCommand]
}

enum BrowserShortcutValidationIssue: Equatable, Sendable {
    case invalidShortcut
    case reservedByCrest(
        shortcut: BrowserShortcut,
        commands: [BrowserCommand]
    )
}
