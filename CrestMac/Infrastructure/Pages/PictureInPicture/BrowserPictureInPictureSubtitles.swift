import Foundation
import Observation

/// The Page Subtitles the floated video shows now, as the source page's
/// bridge reports them. The player draws them over the video.
@MainActor
@Observable
final class BrowserPictureInPictureSubtitles {
    // MARK: - Variables

    /// The lines shown now, or none.
    private(set) var text = BrowserPageSubtitleText.none

    // MARK: - Mutators

    func show(_ text: BrowserPageSubtitleText) {
        guard text != self.text else { return }
        self.text = text
    }

    func clear() {
        show(.none)
    }
}
