protocol BrowserShortcutSearchProviding {
    func matches(
        _ command: BrowserCommand,
        currentShortcut: BrowserShortcut?,
        query: String
    ) -> Bool
}
