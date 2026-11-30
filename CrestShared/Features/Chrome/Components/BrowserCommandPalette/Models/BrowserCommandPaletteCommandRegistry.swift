import Foundation

/// The host operations and shortcut labels that the core cannot present itself.
@MainActor
struct BrowserCommandPaletteCommandRegistry {
    // MARK: - Variables

    var shortcut: (ShortcutCommand) -> BrowserShortcut? = { _ in nil }
    var perform: (ShortcutCommand) -> Bool
    var openSettings: (BrowserSettingsDestination) -> Bool = { _ in false }
    var switchSpace: (UUID) -> Bool = { _ in false }
    var reopenArchivedTab: (UUID) -> Bool = { _ in false }
    var copy: (String) -> Void = { _ in }
}
