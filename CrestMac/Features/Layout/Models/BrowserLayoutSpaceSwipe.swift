import SwiftUI

/// Where a Space swipe stands for the pieces of a customized layout that
/// show the shown Space's own things across a bar or down a rail, such as
/// its pinned tabs: the two Spaces in view, and how far the swipe has gone
/// from the one to the other.
///
/// It follows the pager's snapshots the way the pager's other leaves do,
/// without observing the pager. It changes frame by frame only while a swipe
/// moves, and only the pieces that slide with it read it, so the rest of
/// the window redraws nothing.
@MainActor @Observable
final class BrowserLayoutSpaceSwipe {
    // MARK: - Static Variables

    /// The longest a piece stands on the Space the pager came to rest on
    /// while the window shows another.
    private static let landingWait = Duration.seconds(1)

    // MARK: - Types

    /// Two Spaces side by side and how far the swipe stands between them.
    struct Sample: Equatable {
        /// The Space the swipe moves from, at the leading side.
        let leadingID: UUID
        /// The Space beside it, at the trailing side.
        let trailingID: UUID
        /// How far the swipe has gone from the leading Space to the
        /// trailing one, from 0 to 1.
        let fraction: CGFloat

        /// `start` at the leading Space and `end` at the trailing one, at
        /// the swipe's place between them.
        func ease(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
            start + (end - start) * fraction
        }

        /// How far toward the trailing side the Space `id`'s page stands
        /// where the trailing page starts `step` after the leading one: the
        /// leading page as far out as the swipe has gone, the trailing one
        /// what is left.
        func offset(of id: UUID, step: CGFloat) -> CGFloat {
            (id == leadingID ? -fraction : 1 - fraction) * step
        }

        /// How opaque the Space `id`'s page is where pages fade rather than
        /// slide: the one the swipe moves toward over the one it leaves.
        func opacity(of id: UUID) -> CGFloat {
            id == leadingID ? 1 - fraction : fraction
        }
    }

    // MARK: - Variables

    /// The two Spaces a swipe has in view, the one it came to rest on until
    /// the window shows it, or nil while the window shows the Space the
    /// pager rests on.
    private(set) var sample: Sample?
    @ObservationIgnored private var presentation: SpacePagerPresentation?
    /// The Space the window shows.
    @ObservationIgnored private var shownSpaceID: @MainActor () -> UUID? = { nil }
    /// Counts the pager's moves, so a wait for the window to show the Space
    /// one came to rest on ends when another begins.
    @ObservationIgnored private var move = 0

    // MARK: - Actions - Presentation

    func connect(_ presentation: SpacePagerPresentation?, shownSpaceID: @escaping @MainActor () -> UUID?) {
        self.shownSpaceID = shownSpaceID
        guard self.presentation !== presentation else { return }
        disconnect()
        self.presentation = presentation
        presentation?.observe(owner: self) { [weak self] in self?.receive($0) }
    }

    func disconnect() {
        presentation?.removeObserver(owner: self)
        presentation = nil
        move &+= 1
        sample = nil
    }

    /// The Spaces the window shows now, in the order they stand: the two a
    /// swipe has in view, or the shown Space `shownID` alone.
    func spaceIDs(shownID: UUID?) -> [UUID] {
        guard let sample else { return shownID.map { [$0] } ?? [] }
        return sample.leadingID == sample.trailingID ? [sample.leadingID] : [sample.leadingID, sample.trailingID]
    }

    private func receive(_ snapshot: SpacePagerPresentation.Snapshot) {
        guard snapshot.phase != .idle,
            let interpolation = SpacePagerInterpolation(position: snapshot.position, count: snapshot.spaceIDs.count),
            interpolation.lower != interpolation.upper
        else {
            guard let sample else { return }
            // The pager comes to rest on a Space before the window shows it.
            // Stand on that Space until the window does, so a piece never
            // shows the Space the pager left in between.
            let restingID = snapshot.destinationID ?? sample.leadingID
            let resting = Sample(leadingID: restingID, trailingID: restingID, fraction: 0)
            if sample != resting { self.sample = resting }
            move &+= 1
            letGo(on: restingID, move: move, by: .now + Self.landingWait)
            return
        }
        move &+= 1
        let next = Sample(
            leadingID: snapshot.spaceIDs[interpolation.lower], trailingID: snapshot.spaceIDs[interpolation.upper],
            fraction: interpolation.fraction)
        if sample != next { sample = next }
    }

    /// Lets go of the Space `restingID` the pager came to rest on once the
    /// window shows it, or by `deadline` where the window shows another,
    /// unless the pager moves again first.
    private func letGo(on restingID: UUID, move: Int, by deadline: ContinuousClock.Instant) {
        guard move == self.move else { return }
        guard shownSpaceID() != restingID, ContinuousClock.now < deadline else {
            sample = nil
            return
        }
        withObservationTracking {
            _ = shownSpaceID()
        } onChange: {
            Task { @MainActor [weak self] in self?.letGo(on: restingID, move: move, by: deadline) }
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(until: deadline)
            self?.letGo(on: restingID, move: move, by: deadline)
        }
    }
}
