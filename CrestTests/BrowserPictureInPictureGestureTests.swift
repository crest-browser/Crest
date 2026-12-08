import AppKit
import Testing

@testable import Crest

@MainActor
@Suite("Picture in Picture Gestures")
struct BrowserPictureInPictureGestureTests {
    private typealias Window = BrowserPictureInPictureWindow

    @Test("Momentum after a swipe, and the rest of a gesture a click or timeout ended, are held back")
    func momentumGuard() {
        let swallowed = Window.MomentumGuard.Verdict(swallows: true, ends: false)
        let passed = Window.MomentumGuard.Verdict(swallows: false, ends: false)
        let over = Window.MomentumGuard.Verdict(swallows: false, ends: true)

        // Momentum is held back until the next gesture or three seconds.
        var guarded = Window.MomentumGuard(endedAt: 10)
        #expect(guarded.verdict(phase: [], momentumPhase: .changed, time: 11) == swallowed)
        #expect(
            guarded.verdict(phase: [], momentumPhase: .ended, time: 11)
                == Window.MomentumGuard.Verdict(swallows: true, ends: true))
        #expect(guarded.verdict(phase: [], momentumPhase: [], time: 11) == passed)
        #expect(guarded.verdict(phase: .began, momentumPhase: [], time: 11) == over)
        #expect(guarded.verdict(phase: [], momentumPhase: .changed, time: 13.5) == over)

        // Leftovers are held back until their gesture ends or a new one begins.
        var leftovers = Window.MomentumGuard(endedAt: 10, holdsLeftovers: true)
        #expect(leftovers.verdict(phase: .changed, momentumPhase: [], time: 10.5) == swallowed)
        #expect(leftovers.verdict(phase: .ended, momentumPhase: [], time: 10.6) == swallowed)
        #expect(!leftovers.holdsLeftovers)
        #expect(leftovers.verdict(phase: .changed, momentumPhase: [], time: 10.7) == passed)

        for start in [NSEvent.Phase.mayBegin, .began] {
            var fresh = Window.MomentumGuard(endedAt: 10, holdsLeftovers: true)
            #expect(fresh.verdict(phase: start, momentumPhase: [], time: 10.5) == over)
        }

        var lifted = Window.MomentumGuard(endedAt: 10)
        #expect(lifted.verdict(phase: .changed, momentumPhase: [], time: 10.5) == passed)
    }
}
