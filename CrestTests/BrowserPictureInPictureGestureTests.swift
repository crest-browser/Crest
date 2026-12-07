import AppKit
import Testing

@testable import Crest

@MainActor
@Suite("Picture in Picture Gestures")
struct BrowserPictureInPictureGestureTests {
    private typealias Window = BrowserPictureInPictureWindow

    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let aspect: CGFloat = 16.0 / 9.0
    private let start = CGRect(x: 600, y: 400, width: 360, height: 202.5)

    @Test("A swipe carries the window with the fingers whatever the scrolling direction")
    func swipeFollowsFingers() {
        // Fingers moving right and down: natural scrolling reports positive
        // deltas, the reversed setting negative ones.
        for (delta, inverted) in [(CGVector(dx: 30, dy: 20), true), (CGVector(dx: -30, dy: -20), false)] {
            var swipe = Window.Swipe(original: start, time: 0)
            let step = swipe.receive(
                scrollingDelta: delta, phase: .began, momentumPhase: [], invertedFromDevice: inverted, time: 0)
            #expect(step == .moved)
            #expect(swipe.frame.minX == start.minX + 30)
            #expect(swipe.frame.minY == start.minY - 20)
            #expect(swipe.frame.size == start.size)
        }
    }

    @Test("Only a phased precise scroll starts a swipe, and momentum never moves it")
    func momentumIsIgnored() {
        #expect(Window.Swipe.begins(phase: .began, momentumPhase: [], hasPreciseScrollingDeltas: true))
        #expect(!Window.Swipe.begins(phase: [], momentumPhase: [], hasPreciseScrollingDeltas: false))
        #expect(!Window.Swipe.begins(phase: [], momentumPhase: .began, hasPreciseScrollingDeltas: true))

        var swipe = Window.Swipe(original: start, time: 0)
        let step = swipe.receive(
            scrollingDelta: CGVector(dx: 200, dy: 0), phase: [], momentumPhase: .changed,
            invertedFromDevice: true, time: 0.01)
        #expect(step == .ignored)
        #expect(swipe.frame == start)
    }

    @Test("A fast swipe throws to the corner a mouse flick of the same motion picks")
    func fastSwipeThrowsLikeTheMouse() {
        var swipe = Window.Swipe(original: start, time: 0)
        var mouse = Window.Flick(start: Window.PointerSample(location: .zero, time: 0))
        // Fingers move right and up at 2000 pt/s for 0.05 s, then lift.
        for index in 1...5 {
            let time = Double(index) * 0.01
            _ = swipe.receive(
                scrollingDelta: CGVector(dx: 20, dy: -6), phase: .changed, momentumPhase: [],
                invertedFromDevice: true, time: time)
            mouse.record(Window.PointerSample(location: CGPoint(x: 20 * index, y: 6 * index), time: time))
        }
        #expect(
            swipe.receive(
                scrollingDelta: .zero, phase: .ended, momentumPhase: [], invertedFromDevice: true, time: 0.055)
                == .lifted)

        let velocity = swipe.velocity(at: 0.055)
        let mouseVelocity = mouse.velocity(at: Window.PointerSample(location: CGPoint(x: 100, y: 30), time: 0.055))
        #expect(velocity != nil)
        #expect(velocity == mouseVelocity)
        guard let velocity else { return }

        let target = Window.thrown(swipe.frame, velocity: velocity, in: screen)
        #expect(target.maxX == screen.maxX - Window.inset)
        #expect(target.maxY == screen.maxY - Window.inset)
    }

    @Test("A slow or paused swipe doesn't throw, and settles on screen")
    func slowSwipeSettles() {
        var slow = Window.Swipe(original: start, time: 0)
        for index in 1...10 {
            _ = slow.receive(
                scrollingDelta: CGVector(dx: 2, dy: 0), phase: .changed, momentumPhase: [],
                invertedFromDevice: true, time: Double(index) * 0.016)
        }
        #expect(slow.velocity(at: 0.17) == nil)

        var paused = Window.Swipe(original: start, time: 0)
        _ = paused.receive(
            scrollingDelta: CGVector(dx: 200, dy: 0), phase: .changed, momentumPhase: [],
            invertedFromDevice: true, time: 0.05)
        #expect(paused.velocity(at: 0.3) == nil)

        // A window swiped past the screen's edge settles back inside it.
        let dropped = start.offsetBy(dx: 1200, dy: 0)
        let settled = Window.resized(dropped, to: dropped.width, in: screen, borderWidth: 0, aspect: aspect)
        #expect(settled.maxX == screen.maxX)
        #expect(settled.minY == dropped.minY)
    }

    @Test("A pointer a mouse moved during a swipe counts as moved; one left alone doesn't")
    func pointerMoveIsNoticed() {
        let start = CGPoint(x: 700, y: 500)
        #expect(!Window.Swipe.pointerMoved(from: start, to: start))
        #expect(!Window.Swipe.pointerMoved(from: start, to: CGPoint(x: 701, y: 501)))
        #expect(Window.Swipe.pointerMoved(from: start, to: CGPoint(x: 740, y: 500)))
    }

    @Test("Momentum after a swipe is held back until the next gesture or three seconds")
    func momentumGuard() {
        var guarded = Window.MomentumGuard(endedAt: 10)
        let swallowed = Window.MomentumGuard.Verdict(swallows: true, ends: false)
        let passed = Window.MomentumGuard.Verdict(swallows: false, ends: false)
        let over = Window.MomentumGuard.Verdict(swallows: false, ends: true)

        #expect(guarded.verdict(phase: [], momentumPhase: .changed, time: 11) == swallowed)
        #expect(
            guarded.verdict(phase: [], momentumPhase: .ended, time: 11)
                == Window.MomentumGuard.Verdict(swallows: true, ends: true))
        #expect(guarded.verdict(phase: [], momentumPhase: [], time: 11) == passed)
        #expect(guarded.verdict(phase: .began, momentumPhase: [], time: 11) == over)
        #expect(guarded.verdict(phase: [], momentumPhase: .changed, time: 13.5) == over)
    }

    @Test("The rest of a gesture a click or timeout ended is held back until it ends or a new one begins")
    func leftoversAreHeldBack() {
        let swallowed = Window.MomentumGuard.Verdict(swallows: true, ends: false)
        let passed = Window.MomentumGuard.Verdict(swallows: false, ends: false)
        let over = Window.MomentumGuard.Verdict(swallows: false, ends: true)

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
