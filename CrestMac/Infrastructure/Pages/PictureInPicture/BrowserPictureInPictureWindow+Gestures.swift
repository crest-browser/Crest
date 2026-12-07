import AppKit

/// The parts of moving the player that depend only on the input: when a
/// release throws the window, how a two-finger swipe carries it, and how long
/// the system's momentum after a swipe is held back. The window feeds them
/// events and applies the frames they give.
extension BrowserPictureInPictureWindow {
    // MARK: - Types

    /// Where the pointer, or the fingers carrying the window, was at a moment.
    struct PointerSample: Equatable {
        let location: CGPoint
        let time: TimeInterval
    }

    /// The last moments of a move, which decide whether letting go throws the
    /// window toward a corner. A mouse drag and a two-finger swipe share it,
    /// so both throw by the same rule.
    struct Flick {
        // MARK: - Static Variables

        /// How far back the samples that measure a throw reach.
        private static let span: TimeInterval = 0.12
        /// Waiting this long before letting go cancels a throw.
        private static let pause: TimeInterval = 0.075
        private static let minimumDistance: CGFloat = 42
        private static let minimumSpeed: CGFloat = 950

        // MARK: - Variables

        private(set) var samples: [PointerSample]

        // MARK: - Initializers

        init(start: PointerSample) {
            samples = [start]
        }

        // MARK: - Actions - Measuring

        mutating func record(_ sample: PointerSample) {
            samples.removeAll { sample.time - $0.time > Self.span }
            samples.append(sample)
        }

        /// The throw's velocity in points a second, or nil when letting go at
        /// `release` doesn't throw. The final part of the move decides, so
        /// waiting before letting go cancels a throw, even after a long move.
        func velocity(at release: PointerSample) -> CGVector? {
            guard let last = samples.last, release.time - last.time < Self.pause,
                let first = samples.first(where: { release.time - $0.time <= Self.span })
            else { return nil }
            let elapsed = release.time - first.time
            let dx = release.location.x - first.location.x
            let dy = release.location.y - first.location.y
            let distance = hypot(dx, dy)
            guard elapsed > 0, distance >= Self.minimumDistance, distance / elapsed >= Self.minimumSpeed else {
                return nil
            }
            return CGVector(dx: dx / elapsed, dy: dy / elapsed)
        }
    }

    /// A two-finger swipe on a trackpad carrying the window, from the scroll
    /// events of one gesture; a Magic Mouse scroll carries it too. The window
    /// follows the fingers whatever the natural scrolling setting, and ignores
    /// the momentum the system adds after the fingers lift: the throw comes
    /// from the fingers.
    struct Swipe {
        // MARK: - Static Variables

        /// How far the pointer may drift, in points, and still count as left
        /// alone during a swipe.
        private static let pointerTolerance: CGFloat = 2

        // MARK: - Types

        /// What one scroll event does to the swipe.
        enum Step: Equatable {
            /// The fingers moved the window.
            case moved
            /// The fingers lifted; the window may be thrown.
            case lifted
            /// The system cancelled the gesture; the window stays where it is.
            case cancelled
            /// The system's momentum, which doesn't move the window.
            case ignored
            /// A scroll outside any gesture: the swipe missed its end.
            case stale
        }

        // MARK: - Variables

        let original: CGRect
        private(set) var translation: CGVector = .zero
        /// When the fingers last sent anything, which tells a live swipe from
        /// one that lost its end.
        private(set) var lastEventTime: TimeInterval
        private var flick: Flick

        var frame: CGRect { original.offsetBy(dx: translation.dx, dy: translation.dy) }
        private var location: CGPoint { CGPoint(x: translation.dx, y: translation.dy) }

        // MARK: - Initializers

        init(original: CGRect, time: TimeInterval) {
            self.original = original
            lastEventTime = time
            flick = Flick(start: PointerSample(location: .zero, time: time))
        }

        // MARK: - Actions - Following

        /// Whether a scroll event starts a swipe: the first event of a phased
        /// gesture with precise deltas. A wheel's clicks and the system's
        /// momentum never do.
        static func begins(phase: NSEvent.Phase, momentumPhase: NSEvent.Phase, hasPreciseScrollingDeltas: Bool)
            -> Bool
        {
            phase.contains(.began) && momentumPhase.isEmpty && hasPreciseScrollingDeltas
        }

        /// How far the fingers moved the window for a scroll delta, in screen
        /// points with y up. With natural scrolling the deltas already follow
        /// the fingers; without it the system reverses them, so they reverse
        /// back.
        static func translation(ofScrollingDelta delta: CGVector, invertedFromDevice: Bool) -> CGVector {
            let direction: CGFloat = invertedFromDevice ? 1 : -1
            return CGVector(dx: direction * delta.dx, dy: -direction * delta.dy)
        }

        mutating func receive(
            scrollingDelta: CGVector, phase: NSEvent.Phase, momentumPhase: NSEvent.Phase,
            invertedFromDevice: Bool, time: TimeInterval
        ) -> Step {
            guard momentumPhase.isEmpty else { return .ignored }
            lastEventTime = time
            guard !phase.isEmpty else { return .stale }
            guard !phase.contains(.cancelled) else { return .cancelled }
            let step = Self.translation(ofScrollingDelta: scrollingDelta, invertedFromDevice: invertedFromDevice)
            translation = CGVector(dx: translation.dx + step.dx, dy: translation.dy + step.dy)
            // Lifting is the release, which a mouse never records either.
            guard !phase.contains(.ended) else { return .lifted }
            if step != .zero { flick.record(PointerSample(location: location, time: time)) }
            return .moved
        }

        /// The throw's velocity when the fingers lifted at `time`, by the
        /// mouse's rule, or nil when the swipe doesn't throw.
        func velocity(at time: TimeInterval) -> CGVector? {
            flick.velocity(at: PointerSample(location: location, time: time))
        }

        // MARK: - Actions - Pointer

        /// Whether the pointer moved from where it was when the swipe started.
        /// A two-finger scroll leaves the pointer still, so a move means a
        /// mouse moved it, and the cursor then stays where the person put it.
        static func pointerMoved(from start: CGPoint, to current: CGPoint) -> Bool {
            hypot(current.x - start.x, current.y - start.y) > pointerTolerance
        }
    }

    /// Holds back the momentum the system sends after a swipe. The window has
    /// moved away from the still cursor, so the momentum would otherwise
    /// scroll whatever Crest shows under it. A swipe that a click or the idle
    /// timeout ended may still have fingers on the trackpad; the rest of that
    /// gesture is held back too.
    struct MomentumGuard {
        // MARK: - Static Variables

        static let span: TimeInterval = 3

        // MARK: - Types

        struct Verdict: Equatable {
            /// Whether the event is dropped.
            let swallows: Bool
            /// Whether the guard has nothing left to hold back.
            let ends: Bool
        }

        // MARK: - Variables

        let endedAt: TimeInterval
        /// Whether the swipe's gesture may still be under way, so its later
        /// events are held back until it ends.
        private(set) var holdsLeftovers = false

        // MARK: - Initializers

        init(endedAt: TimeInterval, holdsLeftovers: Bool = false) {
            self.endedAt = endedAt
            self.holdsLeftovers = holdsLeftovers
        }

        // MARK: - Actions - Judging

        /// The guard stands for `span` seconds after the swipe, until the next
        /// gesture begins, or until the momentum ends.
        mutating func verdict(phase: NSEvent.Phase, momentumPhase: NSEvent.Phase, time: TimeInterval) -> Verdict {
            guard !phase.contains(.began), !phase.contains(.mayBegin), time - endedAt <= Self.span else {
                return Verdict(swallows: false, ends: true)
            }
            if holdsLeftovers, !phase.isEmpty, momentumPhase.isEmpty {
                if phase.contains(.ended) || phase.contains(.cancelled) { holdsLeftovers = false }
                return Verdict(swallows: true, ends: false)
            }
            guard !momentumPhase.isEmpty else { return Verdict(swallows: false, ends: false) }
            return Verdict(
                swallows: true, ends: momentumPhase.contains(.ended) || momentumPhase.contains(.cancelled))
        }
    }

    // MARK: - Actions - Geometry

    /// How far `point` lies outside `rect`, or zero inside it.
    static func distance(from point: CGPoint, to rect: CGRect) -> CGFloat {
        hypot(max(rect.minX - point.x, 0, point.x - rect.maxX), max(rect.minY - point.y, 0, point.y - rect.maxY))
    }
}
