import Foundation

/// The host operations and shortcut labels that the core cannot present itself.
@MainActor
struct BrowserCommandPaletteCommandRegistry {
    // MARK: - Variables

    var shortcut: (BrowserCommand) -> BrowserShortcut? = { _ in nil }
    var perform: (BrowserCommand) -> Bool
    var openSettings: (BrowserSettingsDestination) -> Bool = { _ in false }
    var switchSpace: (UUID) -> Bool = { _ in false }
    var reopenArchivedTab: (UUID) -> Bool = { _ in false }
    var copy: (String) -> Void = { _ in }

    var externalApplicationName: (String) -> String? = { _ in nil }
    var openExternalApplication: @MainActor (BrowserCopiedLink, @escaping @MainActor () -> Bool) async throws -> Bool =
        { _, _ in false }
}
