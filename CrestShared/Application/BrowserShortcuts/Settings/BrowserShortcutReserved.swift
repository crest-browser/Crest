/// The platform keeps the shortcut for something of its own, so no command can
/// have it.
struct BrowserShortcutReserved: BrowserShortcutAssignmentResult {
    // MARK: - Variables

    let shortcut: FixedShortcut

    // MARK: - Actions - Settings

    @MainActor
    func apply(
        to model: BrowserShortcutSettingsModel, recording shortcut: BrowserShortcut, for command: BrowserCommand
    ) {
        model.validationIssue = .reservedByCrest(shortcut: shortcut, holder: self.shortcut)
    }
}
