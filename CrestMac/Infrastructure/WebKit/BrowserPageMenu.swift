import AppKit

/// A menu must not answer a document that was replaced while AppKit was tracking it.
@MainActor
final class BrowserPageMenu {
    // MARK: - Variables

    private weak var current: NSMenu?
    private var retired = false

    // MARK: - Actions - Tracking

    func choose(_ rows: [MenuRow], at point: NSPoint, in view: NSView? = nil) -> MenuChoice? {
        guard !retired, current == nil, !rows.isEmpty else { return nil }
        var location = point
        let window = view?.window
        if let view {
            if !view.isFlipped { location.y = view.bounds.height - location.y }
            guard view.bounds.contains(location), window?.isKeyWindow == true else { return nil }
        }
        var selected: MenuChoice?
        let menu = CoreAppKitMenu(rows: rows) { selected = $0 }.make()
        current = menu
        defer { current = nil }
        menu.popUp(positioning: nil, at: location, in: view)
        guard !retired else { return nil }
        if let view, view.window !== window || window?.isKeyWindow != true { return nil }
        return selected
    }

    func retire() {
        retired = true
        current?.cancelTracking()
    }
}
