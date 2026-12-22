import AppKit
import SwiftUI

struct BrowserRootCommandPaletteLayer: View {
    let model: BrowserRootModel
    let shortcuts: BrowserShortcutStore?
    var spaceSettingsPresentation: BrowserSpaceSettingsPresentationState? = nil
    let commandSurfaceNamespace: Namespace.ID
    var contentInsets = EdgeInsets()

    @Environment(\.browserMacWindows) private var windows
    @Environment(\.layoutDirection) private var layoutDirection

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // On the window's stage, which plays the palette's arrival and
        // departure in Core Animation.
        BrowserCommandPaletteStageLayer(
            mode: model.isCommandPaletteShown ? model.chrome.commandPaletteMode : nil,
            dimsWindow: true,
            dismiss: model.chrome.dismissCommandPalette,
            palette: palette(for:dismiss:)
        )
    }

    /// The palette `mode` opens, over the Space the window shows, which
    /// `dismiss` closes.
    private func palette(for mode: BrowserCommandPaletteMode, dismiss: @escaping () -> Void) -> some View {
        BrowserCommandPalette(
            browser: model.browser,
            space: paletteSpace,
            selectedTabID: model.browser.shownTab?.id,
            initialQuery: mode.initialQuery,
            commands: model.paletteRegistry(
                windows: windows, layoutDirection: layoutDirection, shortcuts: shortcuts,
                settings: spaceSettingsPresentation),
            surface: mode.surface,
            didCommit: model.paletteDidCommit,
            isSourceAvailable: model.isPaletteSourceAvailable,
            openQuickWindow: { source, url, fallbackInput in
                model.openPaletteQuickWindow(url, from: source, fallbackInput: fallbackInput, windows: windows)
            },
            dismiss: dismiss,
            presentation: .overlay,
            morphNamespace: commandSurfaceNamespace,
            overlayContentInsets: contentInsets,
            destination: model.emptySelectionPaletteActions,
            readPasteboard: BrowserPasteboardStringCache.currentString
        )
        .id(
            BrowserCommandPalettePresentationIdentity(
                mode: mode,
                space: paletteSpace,
                source: model.selectedTabAssignment
            )
        )
        // The same scheme as the address field it grows out of.
        .environment(\.colorScheme, paletteColorScheme)
    }

    /// The palette's scheme: the material color's, over the Space it searches.
    private var paletteColorScheme: ColorScheme {
        let spaceScheme = paletteSpace?.settings.look.shown.colorScheme(over: colorScheme) ?? colorScheme
        return CrestSurfaceTone.shownScheme(over: spaceScheme, window: colorScheme)
    }

    /// The Space the window shows, unless it is being deleted.
    private var paletteSpace: SpaceModel? {
        model.browser.shownSpace
    }
}

/// Caches the pasteboard string by `changeCount` so opening the command
/// palette skips repeated `pboard` IPC when the clipboard has not changed.
@MainActor
enum BrowserPasteboardStringCache {
    private static var lastChangeCount = Int.min
    private static var lastString: String?

    static func currentString() -> String? {
        let pasteboard = NSPasteboard.general
        let count = pasteboard.changeCount
        if count == lastChangeCount {
            return lastString
        }
        guard pasteboard.availableType(from: [.string]) != nil else {
            lastChangeCount = count
            lastString = nil
            return nil
        }
        // Only cache non-nil reads when a string type is advertised so a
        // transient pasteboard-provider timeout stays retryable.
        guard let value = pasteboard.string(forType: .string) else {
            return nil
        }
        lastChangeCount = count
        lastString = value
        return value
    }
}
