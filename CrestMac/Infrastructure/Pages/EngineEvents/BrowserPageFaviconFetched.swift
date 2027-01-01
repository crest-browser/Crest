import Foundation

/// An icon the engine fetched. `source` names the document it belongs to;
/// nil means the current one.
struct BrowserPageFaviconFetched: BrowserPageEngineEvent {
    // MARK: - Variables

    let data: Data?
    let source: URL?

    // MARK: - Actions - Page

    func apply(to page: BrowserPage) {
        if let source {
            let shown = page.pageEngine.currentURL?.absoluteString ?? ""
            let match = try? CrestCore.answer(SamePage(first: source.absoluteString, second: shown))
            guard match?.isSamePage == true else { return }
        }
        page.faviconData = data
    }
}
