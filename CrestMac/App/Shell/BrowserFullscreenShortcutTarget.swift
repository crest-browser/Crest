import AppKit

/// A separate fullscreen window can show a different page from the
/// selected tab in its source window.
@MainActor
protocol BrowserFullscreenShortcutTarget: AnyObject {
    var fullscreenSourceWindow: NSWindow? { get }
    var fullscreenShortcutPage: BrowserPage? { get }
}
