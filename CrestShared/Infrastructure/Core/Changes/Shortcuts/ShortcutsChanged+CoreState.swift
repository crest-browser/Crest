import Foundation

extension ShortcutsChanged {
    /// The core publishes every binding at once.
    @MainActor func apply(to state: CoreState) {
        state.shortcutBindings = bindings
        state.sidebarShortcuts = sidebar
        state.shortcuts = Dictionary(bindings.map { ($0.command, $0) }, uniquingKeysWith: { first, _ in first })
        state.fixedShortcuts = fixed
        state.shortcutsAreCustomized = isCustomized
    }
}

extension ShortcutQuestionAsked {
    /// Only the BrowserShortcutSettingsModel that sent the edit presents it.
    @MainActor func apply(to state: CoreState) {}
}
