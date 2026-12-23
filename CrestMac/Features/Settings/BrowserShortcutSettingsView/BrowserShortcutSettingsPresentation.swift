import CoreGraphics
import Foundation

enum BrowserShortcutSettingsPresentation {
    static let searchPrompt: LocalizedStringResource = "Search shortcuts"
    static let resetCrest: LocalizedStringResource = "Reset All…"
    static let clearShortcut: LocalizedStringResource = "Clear Shortcut"
    static let resetToDefault: LocalizedStringResource = "Reset to Default"
    static let shortcutActions: LocalizedStringResource = "Shortcut Actions"
    static let whenWebsiteUsesKeys: LocalizedStringResource = "When a Website Uses These Keys"
    static let cancel: LocalizedStringResource = "Cancel"
    static let resetAllPrompt: LocalizedStringResource = "Reset all Crest shortcuts?"
    static let resetCrestShortcuts: LocalizedStringResource = "Reset Crest Shortcuts"
    static let resetAllDetail: LocalizedStringResource =
        "Every Crest command will return to its default shortcut."
    static let guidance: LocalizedStringResource = "Click a shortcut, then press the new keys."
    static let unassigned: LocalizedStringResource = "Unassigned"
    static let noKeys: LocalizedStringResource = "No Keys"
    static let numbersDiffer: LocalizedStringResource = "Numbers Differ"
    static let recorderHelp: LocalizedStringResource = "Click, then press the new shortcut"

    static func actionsAccessibilityLabel(title: String) -> LocalizedStringResource {
        "Actions for \(title)"
    }

    static func recorderAccessibilityLabel(title: String) -> LocalizedStringResource {
        "Shortcut for \(title)"
    }
}

enum BrowserShortcutSettingsAccessibilityID {
    static let search = "shortcut-search"
    static let findByKeys = "shortcut-find-by-keys"
    static let filter = "shortcut-filter"
    static let resetAll = "shortcut-reset-all"
    static let question = "shortcut-question"
    static let list = "shortcut-list"
    static let recorderPrefix = "shortcut-"
}

enum BrowserShortcutSettingsMetrics {
    /// Tall enough for a title over a line of small keys, which a row keeps
    /// whether or not it has both.
    static let rowHeight: CGFloat = 44
    static let symbolWidth: CGFloat = 20
    static let dividerInset = CrestSpacing.medium * 2 + symbolWidth
    /// The button that is a row's keys, wide enough for four modifiers and a
    /// named key.
    static let keysSize = CGSize(width: 140, height: 28)
    static let promptScale: CGFloat = 0.75
    static let resetDiameter: CGFloat = 18
    static let resetOutset: CGFloat = 5
    static let findByKeysSize = CGSize(width: 124, height: CrestFieldMetrics.pointerSearchHeight)
}
