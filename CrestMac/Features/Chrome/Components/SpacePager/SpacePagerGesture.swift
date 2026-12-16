import AppKit
import SwiftUI

/// Precise scrolling moves the sidebar in points. Ordinary wheels retain the
/// shared one-intent-per-burst policy; momentum cannot start a second page.
@MainActor
final class SpacePagerGesture<Content: View> {
    private struct Sample {
        let timestamp: TimeInterval
        let position: CGFloat
    }

    private weak var viewport: SpacePagerViewport<Content>?
    private var monitor: Any?
    private var candidate: SpaceScrollGestureRecognizer?
    private var nativeToken: UInt?
    private var claimedGesture = false
    private var samples: [Sample] = []
    private var position: CGFloat = 0
    private let wheel = SpaceScrollGestureEventAdapter()

    init(viewport: SpacePagerViewport<Content>) { self.viewport = viewport }

    func attach(to window: NSWindow?) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        cancelCurrentGesture()
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self else { return event }
            return handle(event)
        }
    }

    func cancelCurrentGesture() {
        candidate = nil
        nativeToken = nil
        claimedGesture = false
        samples.removeAll(keepingCapacity: true)
        position = 0
        wheel.cancelCurrentGesture()
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        guard let viewport, let window = viewport.window, event.window === window else { return event }
        let inside =
            !viewport.isHiddenOrHasHiddenAncestor && viewport.bounds.width > 0
            && viewport.gestureBounds.contains(viewport.convert(event.locationInWindow, from: nil))
        if event.phase.contains(.began) {
            candidate = inside && !viewport.isInteractionLocked ? SpaceScrollGestureRecognizer() : nil
            nativeToken = nil
            claimedGesture = false
            position = 0
            samples = [Sample(timestamp: event.timestamp, position: 0)]
        }
        guard !viewport.isInteractionLocked else {
            cancelCurrentGesture()
            return wheel.handle(
                event, isInside: inside, layoutDirection: viewport.layoutDirection,
                isEnabled: false, onStep: { _ in })
        }
        if !event.momentumPhase.isEmpty { return claimedGesture ? nil : event }
        if event.phase.contains(.ended) || event.phase.contains(.cancelled), let token = nativeToken {
            if event.scrollingDeltaX != 0 {
                _ = move(event, token: token)
            }
            _ = viewport.endInteractiveMotion(
                velocity: velocity(at: event.timestamp), cancelled: event.phase.contains(.cancelled), token: token)
            nativeToken = nil
            candidate = nil
            return nil
        }
        if !event.hasPreciseScrollingDeltas || event.phase.isEmpty || viewport.reduceMotion {
            return wheel.handle(
                event, isInside: inside, layoutDirection: viewport.layoutDirection,
                onStep: viewport.step)
        }
        if event.phase.contains(.mayBegin) { return event }
        if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
            nativeToken = nil
            candidate = nil
            return claimedGesture ? nil : event
        }
        guard event.phase.contains(.began) || event.phase.contains(.changed) else { return event }
        let begins = nativeToken == nil
        if begins {
            // The first point can lean across the swipe. Let the same recognizer
            // as Reduce Motion choose the axis before taking over the scroll.
            guard inside, candidate != nil else {
                candidate = nil
                return event
            }
            let input = SpaceScrollGestureEventAdapter.input(for: event, layoutDirection: viewport.layoutDirection)
            guard candidate?.consume(input, isInside: inside).consumesEvent == true else {
                position += event.scrollingDeltaX
                return event
            }
            candidate = nil
            guard let token = viewport.beginInteractiveMotion() else { return event }
            nativeToken = token
            claimedGesture = true
        }
        guard let nativeToken else { return event }
        guard move(event, token: nativeToken, begins: begins) else {
            cancelCurrentGesture()
            return event
        }
        return nil
    }

    private func move(_ event: NSEvent, token: UInt, begins: Bool = false) -> Bool {
        position += event.scrollingDeltaX
        samples.append(Sample(timestamp: event.timestamp, position: position))
        samples.removeAll { $0.timestamp < event.timestamp - 0.08 }
        // The first update includes the travel before the axis was clear.
        return viewport?.updateInteractiveMotion(deltaX: begins ? position : event.scrollingDeltaX, token: token)
            ?? false
    }

    private func velocity(at timestamp: TimeInterval) -> CGFloat {
        guard let last = samples.last, timestamp - last.timestamp <= 0.08,
            let first = samples.first, last.timestamp > first.timestamp
        else { return 0 }
        return (last.position - first.position) / (last.timestamp - first.timestamp)
    }
}
