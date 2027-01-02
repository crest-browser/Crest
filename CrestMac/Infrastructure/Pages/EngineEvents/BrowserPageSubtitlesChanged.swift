import Foundation

/// The Page Subtitles the page's floated video shows changed: the lines it
/// shows now, or none.
struct BrowserPageSubtitlesChanged: BrowserPageEngineEvent {
    // MARK: - Static Variables

    /// The most text one report carries, as the bridge caps it.
    static let maximumLength = 500

    // MARK: - Variables

    let lines: String

    // MARK: - Initializers

    /// Reads the bridge's message, which is the lines as one string; any
    /// other body is not a report.
    init?(body: Any) {
        guard let lines = body as? String else { return nil }
        self.lines = String(lines.prefix(Self.maximumLength))
    }

    // MARK: - Actions - Page

    func apply(to page: BrowserPage) {
        BrowserPictureInPicturePresenter.showSubtitles(lines, from: page)
    }
}
