import AppKit

extension BrowserMacWindowKind {
    // MARK: - Actions - Placement

    /// Chromium sizes the provider window against the requesting WebContents.
    private func popupFrame(over source: CGRect, in screen: CGRect) -> CGRect {
        let width = min(contentSize.width, screen.width)
        let height = min(contentSize.height, (source.height.rounded(.down) * 0.8).rounded(.down), screen.height)
        return CGRect(
            x: min(max(screen.minX, source.midX - width / 2), screen.maxX - width),
            y: min(max(screen.minY, source.midY - height / 2), screen.maxY - height),
            width: width, height: height)
    }

    func placePopup(_ window: NSWindow, over source: NSView?, fallback: NSWindow?) {
        let parent = source?.window ?? fallback
        guard let screen = parent?.screen ?? window.screen ?? NSScreen.main else { return }
        let page = source.flatMap { view in
            view.window?.convertToScreen(view.convert(view.bounds, to: nil))
        }
        let reference = page.flatMap { $0.isEmpty ? nil : $0 } ?? parent?.frame ?? screen.visibleFrame
        let target = popupFrame(over: reference, in: screen.visibleFrame)
        let content = window.contentRect(forFrameRect: target)
        window.contentMinSize.height = min(window.contentMinSize.height, max(0, content.height))
        window.setFrame(target, display: false)
    }
}
