import AppKit
import QuartzCore

/// Eases a mouse wheel's ticks over one sidebar list, as pages do for the same
/// wheel.
///
/// AppKit moves a list a discrete wheel's whole step in one frame. This takes
/// each tick that lands on the list, the same distance AppKit would move it,
/// and glides there over `CrestMotion.wheelScrollTransition`, quick to start
/// and gentle where it ends. A tick that comes while the list is still gliding
/// adds its distance to where the list is going and keeps the speed the list
/// has, so fast ticks run together into one continuous scroll.
///
/// Everything else stays AppKit's: trackpad gestures and their momentum, the
/// scroll bar, a sideways wheel, and every tick while Reduce Motion is on,
/// which keeps its direct steps. Any of them, scrolling anywhere off the list,
/// or anything else that moves the list, ends a glide where it is.
@MainActor
final class BrowserSidebarWheelScroll {
    // MARK: - Types

    /// One glide, from where the list was when the latest tick came to where
    /// the ticks so far take it, easing out over `duration`.
    ///
    /// Uses a monotonic cubic Hermite spline (`0 <= tangent / delta <= 3`) so
    /// ticks arriving mid-glide preserve the list's current velocity without
    /// overshooting or pulsing, while a glide starting from rest uses the full
    /// `3 * delta` ease-out cubic for immediate response.
    private struct Glide {
        let start: CGFloat
        let target: CGFloat
        /// Normalized starting slope (`initialVelocity * duration`), bounded to
        /// `3 * (target - start)` in the direction of travel for monotonicity.
        let initialTangent: CGFloat
        let startTime: CFTimeInterval
        let duration: CFTimeInterval

        /// How much of the glide is done at `time`, from 0 to 1.
        func progress(at time: CFTimeInterval) -> CGFloat {
            CGFloat(min(max((time - startTime) / duration, 0), 1))
        }

        /// The clip view's origin at `time`, on the Hermite curve.
        func origin(at time: CFTimeInterval) -> CGFloat {
            let u = progress(at: time)
            let u2 = u * u
            let u3 = u2 * u
            let delta = target - start
            return start + delta * (3 * u2 - 2 * u3) + initialTangent * (u3 - 2 * u2 + u)
        }

        /// How fast the origin moves at `time`, in points per second.
        func velocity(at time: CFTimeInterval) -> CGFloat {
            let u = progress(at: time)
            let delta = target - start
            let slope = delta * (6 * u - 6 * u * u) + initialTangent * (3 * u * u - 4 * u + 1)
            return slope / CGFloat(duration)
        }
    }

    // MARK: - Variables

    var onActivityChange: ((Bool) -> Void)?
    private weak var scrollView: NSScrollView?
    private var monitor: Any?
    private var link: CADisplayLink?
    private lazy var frameTarget = FrameTarget(owner: self)
    private var glide: Glide?
    /// Where the glide last put the clip view, so a move by anything else
    /// ends it.
    private var placedOrigin: CGFloat?
    /// Cached hit-test location while a glide is active so rapid ticks at the
    /// same pointer position skip redundant full-window `hitTest` traversals.
    private var lastHitLocation: NSPoint?

    isolated deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
        link?.invalidate()
    }

    // MARK: - Actions - Attaching

    /// Eases the wheel over `scrollView` from now on, and no longer over the
    /// list it eased before.
    func attach(to scrollView: NSScrollView) {
        guard scrollView !== self.scrollView else { return }
        detach()
        self.scrollView = scrollView
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self else { return event }
            return handle(event)
        }
    }

    func detach() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        stop()
        scrollView = nil
    }

    // MARK: - Actions - Wheel

    private func handle(_ event: NSEvent) -> NSEvent? {
        guard let scrollView else { return event }
        let isWheelTick =
            !event.hasPreciseScrollingDeltas && event.phase.isEmpty && event.momentumPhase.isEmpty
            && abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX)
        guard isWheelTick || glide != nil else { return event }
        guard event.window === scrollView.window, lands(event, on: scrollView) else {
            // Scrolling somewhere else ends the glide where it is.
            settle(in: scrollView)
            return event
        }
        guard isWheelTick, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            // Any other scrolling over the list takes it from where it is.
            stop()
            return event
        }
        return glide(byLines: event.scrollingDeltaY, in: scrollView, at: CACurrentMediaTime()) ? nil : event
    }

    /// Whether `event` lands on the list or its scroll bar itself, rather than
    /// on something above it or a scroll view inside it.
    private func lands(_ event: NSEvent, on scrollView: NSScrollView) -> Bool {
        guard !scrollView.isHiddenOrHasHiddenAncestor,
            scrollView.bounds.contains(scrollView.convert(event.locationInWindow, from: nil))
        else { return false }
        if glide != nil, let lastHitLocation,
            abs(lastHitLocation.x - event.locationInWindow.x) < 0.5,
            abs(lastHitLocation.y - event.locationInWindow.y) < 0.5
        {
            return true
        }
        guard let root = scrollView.window?.contentView?.superview ?? scrollView.window?.contentView,
            let hit = root.hitTest(event.locationInWindow)
        else { return false }
        let matched = hit === scrollView || hit.enclosingScrollView === scrollView
        lastHitLocation = matched ? event.locationInWindow : nil
        return matched
    }

    /// Glides the list as far as AppKit would move it for `lines` of the
    /// wheel, on from where a glide under way is going. Returns false when the
    /// list can't move that way and isn't gliding, which leaves the tick to
    /// AppKit.
    private func glide(byLines lines: CGFloat, in scrollView: NSScrollView, at time: CFTimeInterval) -> Bool {
        guard let documentView = scrollView.documentView else { return false }
        let clipView = scrollView.contentView
        let current = clipView.bounds.origin.y
        if let placedOrigin, abs(current - placedOrigin) > 0.5 { stop() }
        let wasIdle = glide == nil
        let distance = lines * scrollView.verticalLineScroll * (documentView.isFlipped ? -1 : 1)
        let landing = onPixels((glide?.target ?? current) + distance, in: scrollView)
        let target = reachable(origin: landing, in: clipView)
        let remaining = target - current
        guard abs(remaining) > 0.5 else {
            // The tick leaves the list where it is, such as one back the
            // other way that cancels what a glide had left: the glide ends
            // there.
            guard glide != nil else { return false }
            place(target, in: scrollView)
            stop()
            return true
        }

        // Preserve velocity across consecutive ticks in the same direction so
        // fast wheel bursts merge into one continuous glide without pulsing.
        var duration = CrestMotion.wheelScrollTransition
        let initialTangent: CGFloat
        if let velocity = glide?.velocity(at: time), velocity * remaining > 0 {
            let maxTangent = 3 * abs(remaining)
            if abs(velocity) * CGFloat(duration) > maxTangent {
                duration = TimeInterval(maxTangent / abs(velocity))
                initialTangent = 3 * remaining
            } else {
                // Keep at least a gentle push when chaining onto a nearly
                // finished tail so the next notch still feels immediate.
                let minTangent = 1.5 * abs(remaining)
                let preserved = max(abs(velocity) * CGFloat(duration), minTangent)
                initialTangent = remaining > 0 ? preserved : -preserved
            }
        } else {
            initialTangent = 3 * remaining
        }
        glide = Glide(
            start: current, target: target, initialTangent: initialTangent, startTime: time, duration: duration)
        placedOrigin = current
        if wasIdle {
            scrollView.flashScrollers()
            onActivityChange?(true)
        }
        startClock(in: scrollView)
        return true
    }

    /// `origin` on the display's pixels, where AppKit lands each step, so the
    /// list comes to rest as sharp as it does without the glide.
    private func onPixels(_ origin: CGFloat, in scrollView: NSScrollView) -> CGFloat {
        let scale = scrollView.window?.backingScaleFactor ?? 1
        return (origin * scale).rounded() / scale
    }

    /// The nearest origin to `origin` the clip view can scroll to.
    private func reachable(origin: CGFloat, in clipView: NSClipView) -> CGFloat {
        var bounds = clipView.bounds
        bounds.origin.y = origin
        return clipView.constrainBoundsRect(bounds).origin.y
    }

    // MARK: - Actions - Frames

    private func startClock(in view: NSView) {
        guard link == nil else { return }
        let link = view.displayLink(target: frameTarget, selector: #selector(FrameTarget.tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// Puts the list where the glide is at `time`, the moment the frame being
    /// drawn reaches the display.
    private func advance(to time: CFTimeInterval) {
        guard let glide, let scrollView, scrollView.window != nil else {
            stop()
            return
        }
        let clipView = scrollView.contentView
        // The scroll bar, a reveal or another gesture moved the list.
        if let placedOrigin, abs(clipView.bounds.origin.y - placedOrigin) > 0.5 {
            stop()
            return
        }
        place(reachable(origin: glide.origin(at: time), in: clipView), in: scrollView)
        placedOrigin = clipView.bounds.origin.y
        if glide.progress(at: time) >= 1 { stop() }
    }

    private func place(_ origin: CGFloat, in scrollView: NSScrollView) {
        let clipView = scrollView.contentView
        guard origin != clipView.bounds.origin.y else { return }
        clipView.scroll(to: NSPoint(x: clipView.bounds.origin.x, y: origin))
        scrollView.reflectScrolledClipView(clipView)
    }

    /// Ends a glide where it is, on the nearest pixel, since nothing else
    /// moves the list on from there. A list something else has moved stays
    /// where that put it.
    private func settle(in scrollView: NSScrollView) {
        guard glide != nil else { return }
        let clipView = scrollView.contentView
        if let placedOrigin, abs(clipView.bounds.origin.y - placedOrigin) <= 0.5 {
            place(reachable(origin: onPixels(placedOrigin, in: scrollView), in: clipView), in: scrollView)
        }
        stop()
    }

    private func stop() {
        let wasActive = glide != nil
        glide = nil
        placedOrigin = nil
        lastHitLocation = nil
        link?.invalidate()
        link = nil
        if wasActive { onActivityChange?(false) }
    }

    /// The run loop retains the display link and its target, never the owner.
    @MainActor
    private final class FrameTarget: NSObject {
        weak var owner: BrowserSidebarWheelScroll?

        init(owner: BrowserSidebarWheelScroll) { self.owner = owner }

        @objc func tick(_ link: CADisplayLink) {
            owner?.advance(to: link.targetTimestamp)
        }
    }
}
