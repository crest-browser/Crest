import Observation
import SwiftUI

/// Where the Space Selector's crest and name stand as the pages slide: the
/// two Spaces the pager stands between and how far it has gone from the
/// first to the second, frame by frame while a swipe tracks or settles; nil
/// while it rests, where the shown Space stands.
@Observable
@MainActor
final class BrowserLayoutSpaceRoll {
    // MARK: - Types

    /// Two Spaces side by side in the pager's order, and how far it has gone
    /// from the first to the second.
    struct Between: Equatable {
        let first: UUID
        let second: UUID
        let fraction: CGFloat
    }

    // MARK: - Variables

    private(set) var between: Between?
    @ObservationIgnored private var presentation: SpacePagerPresentation?
    /// Lets go of the Space the pager came to rest on once the window shows
    /// it.
    @ObservationIgnored private var release: Task<Void, Never>?

    /// Whether it follows a pager, which every change of Space then slides.
    var isFollowing: Bool { presentation != nil }

    // MARK: - Actions - Following

    func connect(_ presentation: SpacePagerPresentation?) {
        guard self.presentation !== presentation else { return }
        disconnect()
        self.presentation = presentation
        presentation?.observe(owner: self) { [weak self] in self?.receive($0) }
    }

    func disconnect() {
        presentation?.removeObserver(owner: self)
        presentation = nil
        release?.cancel()
        release = nil
        between = nil
    }

    private func receive(_ snapshot: SpacePagerPresentation.Snapshot) {
        guard snapshot.phase != .idle,
            let sample = SpacePagerInterpolation(position: snapshot.position, count: snapshot.spaceIDs.count)
        else {
            // The pager comes to rest just before the window shows the Space,
            // in the same turn; let go after it, so the roll never shows the
            // Space it left in between.
            guard between != nil, release == nil else { return }
            release = Task { @MainActor [weak self] in
                guard !Task.isCancelled, let self else { return }
                release = nil
                between = nil
            }
            return
        }
        release?.cancel()
        release = nil
        let next = Between(
            first: snapshot.spaceIDs[sample.lower], second: snapshot.spaceIDs[sample.upper],
            fraction: sample.lower == sample.upper ? 0 : sample.fraction)
        if next != between { between = next }
    }
}
