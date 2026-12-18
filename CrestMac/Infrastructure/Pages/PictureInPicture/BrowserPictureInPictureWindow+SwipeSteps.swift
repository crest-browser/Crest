import AppKit

/// What one scroll event of a swipe does to the window. `Swipe.receive`
/// answers each event with one of these steps, and the window applies it.
extension BrowserPictureInPictureWindow.Swipe {
    /// One scroll event's effect on the swiped window.
    protocol Step {
        /// Applies the step to `window` for an event at `time`. Returns
        /// whether the event belonged to the swipe, so nothing else gets it.
        @MainActor
        func apply(to window: BrowserPictureInPictureWindow, at time: TimeInterval) -> Bool
    }

    /// The fingers moved the window.
    struct Moved: Step {
        let origin: CGPoint

        @MainActor
        func apply(to window: BrowserPictureInPictureWindow, at time: TimeInterval) -> Bool {
            window.setFrameOrigin(origin)
            window.scheduleSwipeIdleTimeout()
            return true
        }
    }

    /// The fingers lifted; the window may be thrown.
    struct Lifted: Step {
        let origin: CGPoint

        @MainActor
        func apply(to window: BrowserPictureInPictureWindow, at time: TimeInterval) -> Bool {
            window.setFrameOrigin(origin)
            window.endSwipe(at: time, throwing: true)
            return true
        }
    }

    /// The system cancelled the gesture; the window stays where it is.
    struct Cancelled: Step {
        @MainActor
        func apply(to window: BrowserPictureInPictureWindow, at time: TimeInterval) -> Bool {
            window.endSwipe(at: time, throwing: false)
            return true
        }
    }

    /// The system's momentum, which doesn't move the window.
    struct Ignored: Step {
        @MainActor
        func apply(to window: BrowserPictureInPictureWindow, at time: TimeInterval) -> Bool {
            true
        }
    }

    /// A scroll outside any gesture: the swipe missed its end.
    struct Stale: Step {
        @MainActor
        func apply(to window: BrowserPictureInPictureWindow, at time: TimeInterval) -> Bool {
            // A wheel's click means the swipe lost its end; the cursor comes
            // back where it is rather than onto the window.
            window.showCursor(placingOnWindow: false)
            window.endSwipe(at: time, throwing: false)
            return false
        }
    }
}
