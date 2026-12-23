import Foundation

/// Other commands hold the shortcut, so binding it waits for the person to
/// choose whether to take it from them.
struct BrowserShortcutInUse: BrowserShortcutAssignmentResult {
    // MARK: - Variables

    let commands: [BrowserCommand]

    /// The holders by name, all the numbers of one row as that row.
    private var names: String {
        let titles = commands.map { command -> LocalizedStringResource in
            guard let target = command.selects, commands.count(where: { $0.selects == target }) > 1 else {
                return command.title
            }
            return target.title
        }
        var listed: [String] = []
        for title in titles.map({ BrowserShortcutLocalization.string($0, locale: .current) })
        where !listed.contains(title) {
            listed.append(title)
        }
        return BrowserShortcutLocalization.list(listed, locale: .current)
    }

    // MARK: - Actions - Settings

    @MainActor
    func question(about request: BrowserShortcutRequest, caps: [KeyCap]) -> BrowserShortcutQuestion? {
        BrowserShortcutQuestion(
            request: request, caps: caps, message: SettingsLabel.usedBy.text.filled(with: names), answer: .replace)
    }
}
