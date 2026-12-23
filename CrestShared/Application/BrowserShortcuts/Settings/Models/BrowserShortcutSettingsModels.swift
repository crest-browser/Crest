struct BrowserShortcutCommandGroup: Equatable, Identifiable, Sendable {
    let section: ShortcutSection
    let commands: [BrowserCommand]

    var id: ShortcutSection { section }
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
