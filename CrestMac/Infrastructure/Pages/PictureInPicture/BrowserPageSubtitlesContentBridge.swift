import Foundation

/// Reads the Page Subtitles a site draws over its video while that video is
/// in Picture in Picture, for the player to show. The canonical JavaScript
/// source, with its Site Caption Readers, lives in `CrestCore` so both
/// engines run the same bridge.
@MainActor
enum BrowserPageSubtitlesContentBridge {
    // MARK: - Static Variables

    static let messageHandlerName = ContentBridge.pageSubtitles.handlerName

    static let source: String = ContentBridge.pageSubtitles.script().source

    /// The bridge as an engine that runs Crest's content bridges itself takes it.
    static var script: BrowserContentScript {
        ContentBridge.pageSubtitles.contentScript()
    }
}
