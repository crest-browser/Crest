import Foundation

/// Which sections of a settings page its list has made rows for, by the
/// anchor each slot draws, so a search result knows when the section it
/// opens at can be scrolled to. Kept off the view graph: rows come and go as
/// the page scrolls, and none of that should redraw the page.
@MainActor
final class BrowserSettingsMadeSections {
    // MARK: - Variables

    private var rowCounts: [String: Int] = [:]

    // MARK: - Actions - Arrival

    /// Whether the list has made rows for the section drawn under `anchor`.
    func contains(named anchor: String) -> Bool {
        (rowCounts[anchor] ?? 0) > 0
    }

    /// Waits until the list has made `target`'s rows, or a few seconds pass
    /// on a page that never does. Answers whether they arrived.
    @discardableResult
    func arrival(of target: BrowserSettingsTarget) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(4)
        while !contains(named: target.anchor), ContinuousClock.now < deadline, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(30))
        }
        return contains(named: target.anchor)
    }

    // MARK: - Mutators

    func rowAppeared(at anchor: String) {
        rowCounts[anchor, default: 0] += 1
    }

    func rowDisappeared(at anchor: String) {
        rowCounts[anchor] = max(0, (rowCounts[anchor] ?? 0) - 1)
    }
}
