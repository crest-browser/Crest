import Foundation
import Observation

/// The Page Subtitles the floated video shows now, as the source page's
/// bridge reports them. The player draws them over the video.
@MainActor
@Observable
final class BrowserPictureInPictureSubtitles {
    // MARK: - Variables

    /// The lines shown now, one per line break, or empty for none.
    private(set) var lines = ""

    // MARK: - Mutators

    func show(_ lines: String) {
        guard lines != self.lines else { return }
        self.lines = lines
    }

    func clear() {
        show("")
    }
}
