import SwiftUI

/// Which sections of a settings page its list has made rows for, so a search
/// result knows when the section it opens at can be scrolled to. Kept off the
/// view graph: rows come and go as the page scrolls, and none of that should
/// redraw the page.
@MainActor
final class BrowserSettingsMadeSections {
    // MARK: - Variables

    private var rowCounts: [BrowserSettingsSectionAnchor: Int] = [:]

    // MARK: - Actions - Arrival

    /// Whether the list has made rows for the section drawn at `anchor`.
    func contains(_ anchor: BrowserSettingsSectionAnchor) -> Bool {
        (rowCounts[anchor] ?? 0) > 0
    }

    /// Waits until the list has made the rows at `anchor`, `isAnswered`
    /// says the page answered the request some other way, or a few seconds
    /// pass on a page that never does. Answers whether the rows arrived.
    func arrival(of anchor: BrowserSettingsSectionAnchor, unless isAnswered: () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(4)
        while !contains(anchor), !isAnswered(), ContinuousClock.now < deadline, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(30))
        }
        return contains(anchor)
    }

    // MARK: - Mutators

    func rowAppeared(at anchor: BrowserSettingsSectionAnchor) {
        rowCounts[anchor, default: 0] += 1
    }

    func rowDisappeared(at anchor: BrowserSettingsSectionAnchor) {
        rowCounts[anchor] = max(0, (rowCounts[anchor] ?? 0) - 1)
    }
}

extension EnvironmentValues {
    /// Where the page being drawn reports the rows its list has made.
    @Entry var browserSettingsMadeSections: BrowserSettingsMadeSections? = nil
}
