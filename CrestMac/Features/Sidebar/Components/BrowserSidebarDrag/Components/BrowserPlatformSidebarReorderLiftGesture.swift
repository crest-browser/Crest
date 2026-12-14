import AppKit
import SwiftUI

/// Pointer drags coexist with row buttons; the browser window draws their previews.
struct BrowserPlatformSidebarReorderLiftGesture: ViewModifier {
    /// A drag must travel this far before it lifts, so a sloppy click still
    /// selects a tab instead of starting a reorder.
    private static let liftDistance: CGFloat = 4

    var isEnabled = true
    /// Takes the pointer moving a lift, from where it began to where it is.
    let moved: (_ startLocation: CGPoint, _ location: CGPoint) -> Void
    /// Takes the pointer letting go.
    let released: () -> Void

    func body(content: Content) -> some View {
        content.simultaneousGesture(pointerDrag, including: isEnabled ? .all : .subviews)
    }

    private var pointerDrag: some Gesture {
        DragGesture(
            minimumDistance: Self.liftDistance,
            coordinateSpace: BrowserSidebarReorderSpace.coordinateSpace
        )
        .onChanged { value in
            moved(value.startLocation, value.location)
        }
        .onEnded { _ in released() }
    }
}

extension BrowserSidebarReorderInputSession {
    /// Tracking a mouse drag can keep a key event out of AppKit's local
    /// monitors. Check only Escape, only while this pointer lift owns input.
    func watchEscape(in reorder: BrowserSidebarReorderContext) {
        guard let session = liftSessionToken else { return }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) {
            [weak state = reorder.state, weak browser = reorder.browser] timer in
            let finished = MainActor.assumeIsolated {
                guard let state, state.sessionToken == session, let browser, NSApp.isActive else {
                    return true
                }
                guard CGEventSource.keyState(.combinedSessionState, key: BrowserShortcutHardwareKeyCode.escape.rawValue)
                else { return false }
                state.abandon()
                browser.tabMultiSelection.clear()
                return true
            }
            if finished { timer.invalidate() }
        }
        RunLoop.main.add(timer, forMode: .common)
    }
}
