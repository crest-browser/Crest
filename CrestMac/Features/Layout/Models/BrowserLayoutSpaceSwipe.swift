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

        /// Whether `other` stands between the same two Spaces.
        func isBetween(sameSpacesAs other: Sample) -> Bool {
            leadingID == other.leadingID && trailingID == other.trailingID
        }
    }

    // MARK: - Variables

    /// The two Spaces a swipe has in view, the one it came to rest on until
    /// the window shows it, or nil while the window shows the Space the
    /// pager rests on.
    private(set) var sample: Sample?
    /// How many Spaces the swipes have carried the pieces across, counted
    /// from anywhere: whole while they rest, moving as the sample's fraction
    /// does, so a slide from one Space to the next animates it from one
    /// whole number to the next, through the halfway point between them,
    /// whichever way the slide goes.
    private(set) var travel: CGFloat = 0
    @ObservationIgnored private var presentation: SpacePagerPresentation?
    /// The Space the window shows.
    @ObservationIgnored private var shownSpaceID: @MainActor () -> UUID? = { nil }
    /// Counts the pager's moves, so a wait for the window to show the Space
    /// one came to rest on ends when another begins.
    @ObservationIgnored private var move = 0
    /// The settling slide the sample is on its way to the end of, which
    /// the pager's frames along it leave alone.
    @ObservationIgnored private var settling: SpacePagerSettlement?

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
        settling = nil
        show(nil)
    }

    /// The Spaces the window shows now, in the order they stand: the two a
    /// swipe has in view, or the shown Space `shownID` alone.
    func spaceIDs(shownID: UUID?) -> [UUID] {
        guard let sample else { return shownID.map { [$0] } ?? [] }
        return sample.leadingID == sample.trailingID ? [sample.leadingID] : [sample.leadingID, sample.trailingID]
    }

    private func receive(_ snapshot: SpacePagerPresentation.Snapshot) {
        if snapshot.phase == .settling, let transition = snapshot.transition, settle(along: transition, in: snapshot) {
            return
        }
        settling = nil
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
            show(resting)
            move &+= 1
            letGo(on: restingID, move: move, by: .now + Self.landingWait)
            return
        }
        move &+= 1
        let next = Sample(
            leadingID: snapshot.spaceIDs[interpolation.lower], trailingID: snapshot.spaceIDs[interpolation.upper],
            fraction: interpolation.fraction)
        show(next)
    }

    /// Sets off for the end of the settling slide `transition` between two
    /// Spaces side by side, on the slide's own curve and clock, as the
    /// pager's pages and every other leaf do, once: frames sampled along the
    /// slide never drive it, as the main thread may draw few of them while
    /// the slide lands. A Space's page that comes into view with it slides in
    /// from beside the other's. A slide that sets off from a Space the
    /// person chose begins on that Space, where no frame yet shows the two,
    /// so the two are the slide's own ends. False for a slide past the Space
    /// beside, which follows the frames instead.
    private func settle(along transition: SpacePagerSettlement, in snapshot: SpacePagerPresentation.Snapshot) -> Bool {
        guard transition != settling else { return true }
        let ends = (transition.startPosition + transition.endPosition) / 2
        guard abs(transition.endPosition - transition.startPosition) <= 1,
            let pair = SpacePagerInterpolation(position: ends, count: snapshot.spaceIDs.count),
            pair.lower != pair.upper, let endID = snapshot.destinationID
        else { return false }
        let leadingID = snapshot.spaceIDs[pair.lower]
        let trailingID = snapshot.spaceIDs[pair.upper]
        guard endID == leadingID || endID == trailingID else { return false }
        move &+= 1
        settling = transition
        // Where the slide sets off, unless a swipe already stands between
        // the two, which the slide goes on from.
        let startID = endID == leadingID ? trailingID : leadingID
        let from =
            sample.map { $0.leadingID == leadingID && $0.trailingID == trailingID } == true
            ? sample : Sample(leadingID: leadingID, trailingID: trailingID, fraction: startID == leadingID ? 0 : 1)
        show(from)
        let landed = Sample(leadingID: leadingID, trailingID: trailingID, fraction: endID == leadingID ? 0 : 1)
        withAnimation(transition.animation) { show(landed) }
        return true
    }

    /// Stands the pieces at `next`, carrying `travel` on by as far as the
    /// swipe moves between the same two Spaces; between two others it goes
    /// on from where it stands, the nearest it can.
    private func show(_ next: Sample?) {
        guard sample != next else { return }
        if let next {
            let from = sample.flatMap { $0.isBetween(sameSpacesAs: next) ? $0.fraction : nil } ?? next.fraction
            travel = (travel - from).rounded() + next.fraction
        } else {
            travel = travel.rounded()
        }
        sample = next
    }

    /// Lets go of the Space `restingID` the pager came to rest on once the
    /// window shows it, or by `deadline` where the window shows another,
    /// unless the pager moves again first.
    private func letGo(on restingID: UUID, move: Int, by deadline: ContinuousClock.Instant) {
        guard move == self.move else { return }
        guard shownSpaceID() != restingID, ContinuousClock.now < deadline else {
            show(nil)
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
