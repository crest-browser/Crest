import AppKit
import WebKit
import XCTest

@testable import Crest

@MainActor
final class BrowserWebHostViewTests: XCTestCase {
    func testWebKeyFallbackPreservesAnExistingNativeHandlerAndRepeat() throws {
        let setup = focusHostSetup()
        let handler = BrowserKeyboardHandlerProbe()
        let terminal = BrowserKeyboardTerminalProbe()
        setup.host.nextResponder = handler
        handler.nextResponder = terminal
        XCTAssertTrue(setup.window.makeFirstResponder(setup.webView))
        let event = try keyboardFallbackEvent(in: setup.window, isRepeat: true)

        setup.host.keyDown(with: event)

        XCTAssertEqual(handler.events.count, 1)
        XCTAssertTrue(handler.events.first === event)
        XCTAssertTrue(terminal.unhandledSelectors.isEmpty)
        XCTAssertTrue(handler.nextResponder === terminal)
        XCTAssertNil(terminal.nextResponder)
    }

    /// A page sees a shortcut before Crest only while focus is in the page's
    /// own view; Crest's views beside it keep Crest's shortcuts first.
    func testOnlyThePageViewAndViewsInsideItArePageContent() {
        let setup = focusHostSetup()
        let inside = NSView()
        setup.webView.addSubview(inside)
        let field = NSTextField(string: "Native field")
        setup.host.addSubview(field)

        XCTAssertTrue(BrowserWebHostView.isPageContent(setup.webView))
        XCTAssertTrue(BrowserWebHostView.isPageContent(inside))
        XCTAssertFalse(BrowserWebHostView.isPageContent(setup.host))
        XCTAssertFalse(BrowserWebHostView.isPageContent(field))
        XCTAssertFalse(BrowserWebHostView.isPageContent(setup.window))
        XCTAssertFalse(BrowserWebHostView.isPageContent(nil))
    }

    /// A page view moving between hosts of one window never leaves it, which
    /// would hide its page from its engine and take its focus. SwiftUI makes
    /// the host a page moves to before it places it, and can dismantle the
    /// host the page leaves first, as when a page enters or leaves full
    /// screen; an older claim placed late never takes the view from a newer
    /// host.
    func testPageViewStaysInItsWindowAsItMovesBetweenHosts() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = root
        let page = BrowserWindowDepartureProbe(frame: root.bounds)
        let standard = BrowserWebHostView(frame: root.bounds)
        root.addSubview(standard)
        standard.attach(page)
        XCTAssertTrue(window.makeFirstResponder(page))

        let fullScreen = BrowserWebHostView(frame: root.bounds)
        fullScreen.attach(page)
        standard.dismantle()
        standard.removeFromSuperview()
        root.addSubview(fullScreen)
        XCTAssertTrue(page.superview === fullScreen)

        fullScreen.dismantle()
        fullScreen.removeFromSuperview()
        let late = BrowserWebHostView(frame: root.bounds)
        late.attach(page)
        let returning = BrowserWebHostView(frame: root.bounds)
        returning.attach(page)
        root.addSubview(returning)
        root.addSubview(late)
        XCTAssertTrue(page.superview === returning)

        XCTAssertEqual(page.windowDepartures, 0)
        XCTAssertTrue(window.firstResponder === page)
        returning.detach()
        late.detach()
    }

    /// A page its host keeps off screen, as a Space the window does not show
    /// does, leaves the window with that host rather than staying in it out
    /// of sight, where it would count as presented and take focus.
    func testHiddenPageLeavesTheWindowWithItsHost() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = root
        let page = BrowserWindowDepartureProbe(frame: root.bounds)
        let offScreen = BrowserWebHostView(frame: root.bounds)
        offScreen.updatePresentation(.hidden)
        root.addSubview(offScreen)
        offScreen.attach(page)

        offScreen.dismantle()

        XCTAssertNil(page.window)
    }

    /// A page that keeps rendering out of sight, as one whose video plays in
    /// Picture in Picture does, stays in its window when its host lets go,
    /// where it takes no clicks or keyboard, until a host shows it again or
    /// its page stops rendering, which takes it out of the window.
    func testPageRenderingOutOfSightStaysInItsWindowUntilItStops() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = root
        let frame = try XCTUnwrap(root.superview)
        let centre = NSPoint(x: frame.bounds.midX, y: frame.bounds.midY)
        let page = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let leaving = BrowserWebHostView(frame: root.bounds)
        root.addSubview(leaving)
        leaving.attach(page)
        XCTAssertTrue(window.makeFirstResponder(page))

        page.keepsRenderingOutOfSight = true
        leaving.detach()

        XCTAssertTrue(page.window === window)
        XCTAssertEqual(page.windowDepartures, 0)
        XCTAssertFalse(window.firstResponder === page)
        XCTAssertEqual(page.alphaValue, 0)
        let container = try XCTUnwrap(page.superview)
        XCTAssertTrue(container.superview === frame)
        XCTAssertNil(container.hitTest(centre))

        let returning = BrowserWebHostView(frame: root.bounds)
        root.addSubview(returning)
        returning.attach(page)
        page.keepsRenderingOutOfSight = false

        XCTAssertTrue(page.superview === returning)
        XCTAssertEqual(page.alphaValue, 1)
        XCTAssertEqual(page.windowDepartures, 0)
        XCTAssertNil(container.superview)

        page.keepsRenderingOutOfSight = true
        returning.detach()
        let secondContainer = try XCTUnwrap(page.superview)
        XCTAssertTrue(secondContainer.superview === frame)
        page.keepsRenderingOutOfSight = false

        XCTAssertNil(page.window)
        XCTAssertEqual(page.alphaValue, 1)
        XCTAssertNil(secondContainer.superview)
    }

    /// A page that keeps rendering out of sight, shown in a Space the window
    /// stops showing, waits in the window out of sight, since WebKit stops
    /// drawing a page in a hidden view, and comes back to its host once the
    /// window shows that Space again. A page that stops rendering returns to
    /// its host there, as any page in a hidden Space stays in its host.
    func testPageRenderingOutOfSightWaitsOutOfSightWhileItsSpaceIsHidden() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = root
        let frame = try XCTUnwrap(root.superview)
        let space = NSView(frame: root.bounds)
        root.addSubview(space)
        let page = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let host = BrowserWebHostView(frame: root.bounds)
        space.addSubview(host)
        host.attach(page)

        page.keepsRenderingOutOfSight = true
        space.isHidden = true

        XCTAssertTrue(page.window === window)
        XCTAssertFalse(page.isDescendant(of: space))
        XCTAssertEqual(page.alphaValue, 0)
        XCTAssertTrue(page.superview?.superview === frame)
        host.attach(page)
        XCTAssertFalse(page.isDescendant(of: space))

        space.isHidden = false

        XCTAssertTrue(page.superview === host)
        XCTAssertEqual(page.alphaValue, 1)
        XCTAssertEqual(page.windowDepartures, 0)

        page.keepsRenderingOutOfSight = false
        space.isHidden = true
        XCTAssertTrue(page.superview === host)
        page.keepsRenderingOutOfSight = true
        XCTAssertFalse(page.isDescendant(of: space))
        page.keepsRenderingOutOfSight = false

        XCTAssertTrue(page.superview === host)
        XCTAssertEqual(page.alphaValue, 1)
        XCTAssertEqual(page.windowDepartures, 0)
        host.detach()
    }

    /// A window that closes takes out the page views kept in it out of
    /// sight, and a host leaving a closing window never parks its page there,
    /// nor keeps any page there for a host to take its place. A page a host
    /// in another window claims goes there with the focus it was parked with,
    /// though a stale update cleared that host's own.
    func testClosingWindowTakesOutPagesRenderingOutOfSight() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        window.isReleasedWhenClosed = false
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = root
        let parked = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let letGo = BrowserWebHostView(frame: root.bounds)
        root.addSubview(letGo)
        letGo.attach(parked)
        parked.keepsRenderingOutOfSight = true
        letGo.detach()
        XCTAssertTrue(BrowserWebHostView.isParkedOutOfSight(parked))
        let shown = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let host = BrowserWebHostView(frame: root.bounds)
        root.addSubview(host)
        host.attach(shown)
        shown.keepsRenderingOutOfSight = true
        let plain = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let plainHost = BrowserWebHostView(frame: root.bounds)
        root.addSubview(plainHost)
        plainHost.attach(plain)
        let claimed = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let controller = BrowserWebFocusRestorationController(webView: claimed)
        let claimedLetGo = BrowserWebHostView(frame: root.bounds)
        root.addSubview(claimedLetGo)
        claimedLetGo.attach(claimed, focusRestoration: controller)
        claimed.keepsRenderingOutOfSight = true
        claimedLetGo.detach()
        XCTAssertTrue(BrowserWebHostView.isParkedOutOfSight(claimed))
        let otherWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let otherRoot = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        otherWindow.contentView = otherRoot
        let hiddenSpace = NSView(frame: otherRoot.bounds)
        hiddenSpace.isHidden = true
        otherRoot.addSubview(hiddenSpace)
        let hiddenHost = BrowserWebHostView(frame: otherRoot.bounds)
        hiddenSpace.addSubview(hiddenHost)
        hiddenHost.attach(claimed)
        XCTAssertTrue(claimed.window === window)
        XCTAssertNil(hiddenHost.focusRestoration)

        window.close()
        plainHost.dismantle()

        XCTAssertTrue(claimed.window === otherWindow)
        hiddenSpace.isHidden = false
        XCTAssertTrue(claimed.superview === hiddenHost)
        XCTAssertTrue(hiddenHost.focusRestoration === controller)
        claimed.keepsRenderingOutOfSight = false
        hiddenHost.detach()

        XCTAssertNil(plain.window)
        XCTAssertFalse(BrowserWebHostView.isParkedOutOfSight(plain))

        XCTAssertNil(parked.window)
        XCTAssertEqual(parked.alphaValue, 1)
        XCTAssertFalse(BrowserWebHostView.isParkedOutOfSight(parked))

        host.removeFromSuperview()

        XCTAssertNil(shown.window)
        XCTAssertFalse(BrowserWebHostView.isParkedOutOfSight(shown))
        parked.keepsRenderingOutOfSight = false
        shown.keepsRenderingOutOfSight = false
        host.detach()
    }

    /// A tab switch keeps the page left on screen above the one shown for a
    /// few frames. A press then belongs to the page shown: the other one
    /// leaves the window with the drags and the release that follow it.
    func testAPageHeldAboveItsReplacementTakesNoPress() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let host = BrowserWebHostView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = host
        let left = BrowserHeldPageProbe(frame: host.bounds)
        let shown = BrowserHeldPageProbe(frame: host.bounds)
        host.attach(left)

        host.attach(shown)

        XCTAssertTrue(host.subviews.last === left)
        XCTAssertTrue(host.hitTest(NSPoint(x: 320, y: 240)) === shown)
        host.detach()
    }

    private func keyboardFallbackEvent(
        in window: NSWindow,
        type: NSEvent.EventType = .keyDown,
        isRepeat: Bool = false
    ) throws -> NSEvent {
        try XCTUnwrap(
            NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: [],
                timestamp: 1,
                windowNumber: window.windowNumber,
                context: nil,
                characters: "z",
                charactersIgnoringModifiers: "z",
                isARepeat: isRepeat,
                keyCode: 6
            )
        )
    }

    func testFocusPolicyRequiresAPermittedOwnerAndNoCompetingPresentation() {
        let allowed = BrowserWebFocusRestorationGate(
            browserChromeOwnsFocus: false,
            pageChromeOwnsFocus: false
        )

        XCTAssertTrue(
            restorationPolicyAllows(gate: allowed)
        )
        XCTAssertFalse(
            restorationPolicyAllows(
                gate: BrowserWebFocusRestorationGate(
                    browserChromeOwnsFocus: true,
                    pageChromeOwnsFocus: false
                )
            )
        )
        XCTAssertFalse(
            restorationPolicyAllows(
                gate: BrowserWebFocusRestorationGate(
                    browserChromeOwnsFocus: false,
                    pageChromeOwnsFocus: true
                )
            )
        )
        XCTAssertFalse(
            restorationPolicyAllows(gate: allowed, currentOwner: .other)
        )
        XCTAssertTrue(
            restorationPolicyAllows(
                gate: allowed,
                currentOwner: .departingWebContent
            )
        )
        XCTAssertFalse(
            restorationPolicyAllows(gate: allowed, windowHasAttachedSheet: true)
        )
        XCTAssertFalse(
            restorationPolicyAllows(gate: allowed, menuIsTracking: true)
        )
        XCTAssertFalse(
            restorationPolicyAllows(gate: allowed, accessibilityOwnsFocus: true)
        )
        XCTAssertFalse(
            restorationPolicyAllows(gate: allowed, windowIsKey: false)
        )
        XCTAssertFalse(
            restorationPolicyAllows(gate: allowed, applicationIsActive: false)
        )
    }

    func testPageTakesOnlyAKeyboardNothingHolds() {
        let setup = focusHostSetup()
        let open = BrowserWebFocusRestorationGate(browserChromeOwnsFocus: false, pageChromeOwnsFocus: false)
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 120, height: 22))
        setup.host.addSubview(field)
        setup.window.makeFirstResponder(field)

        XCTAssertFalse(takeUnheldKeyboard(setup, gate: open))
        XCTAssertFalse(setup.window.firstResponder === setup.webView)

        setup.window.makeFirstResponder(nil)
        XCTAssertFalse(takeUnheldKeyboard(setup, gate: .suppressed))
        XCTAssertFalse(takeUnheldKeyboard(setup, gate: open, menuIsTracking: true))
        XCTAssertFalse(takeUnheldKeyboard(setup, gate: open, windowIsKey: false))
        XCTAssertTrue(takeUnheldKeyboard(setup, gate: open))
        XCTAssertTrue(setup.window.firstResponder === setup.webView)
    }

    private func takeUnheldKeyboard(
        _ setup: FocusHostSetup,
        gate: BrowserWebFocusRestorationGate,
        menuIsTracking: Bool = false,
        windowIsKey: Bool = true
    ) -> Bool {
        setup.controller.takeUnheldKeyboard(
            in: setup.host,
            gate: gate,
            applicationIsActive: true,
            menuIsTracking: menuIsTracking,
            windowIsKey: windowIsKey
        )
    }

    private func restorationPolicyAllows(
        gate: BrowserWebFocusRestorationGate,
        currentOwner: BrowserWebFocusRestorationCurrentOwner = .neutral,
        windowHasAttachedSheet: Bool = false,
        menuIsTracking: Bool = false,
        accessibilityOwnsFocus: Bool = false,
        windowIsKey: Bool = true,
        applicationIsActive: Bool = true
    ) -> Bool {
        gate.allowsRestoration(
            hasPendingCandidate: true,
            candidateBelongsToWebView: true,
            windowIsKey: windowIsKey,
            applicationIsActive: applicationIsActive,
            windowHasAttachedSheet: windowHasAttachedSheet,
            menuIsTracking: menuIsTracking,
            accessibilityOwnsFocus: accessibilityOwnsFocus,
            currentOwner: currentOwner
        )
    }

    private func focusHostSetup(window providedWindow: NSWindow? = nil) -> FocusHostSetup {
        let host = BrowserWebHostView(
            frame: NSRect(x: 0, y: 0, width: 640, height: 480)
        )
        let window =
            providedWindow
            ?? NSWindow(
                contentRect: host.frame,
                styleMask: [.titled],
                backing: .buffered,
                defer: false
            )
        let webView = BrowserDesktopWebView(
            frame: host.bounds,
            configuration: WKWebViewConfiguration()
        )
        let controller = BrowserWebFocusRestorationController(webView: webView)
        webView.focusRestoration = controller
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        host.attach(webView, focusRestoration: controller)
        addTeardownBlock {
            window.orderOut(nil)
            host.detach()
        }
        return FocusHostSetup(
            window: window,
            host: host,
            webView: webView,
            controller: controller
        )
    }
}

@MainActor
private final class BrowserKeyboardTerminalProbe: NSResponder {
    var unhandledSelectors: [Selector] = []

    override func noResponder(for eventSelector: Selector) {
        unhandledSelectors.append(eventSelector)
    }
}

@MainActor
private final class BrowserKeyboardHandlerProbe: NSResponder {
    var events: [NSEvent] = []
    var onKeyDown: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        events.append(event)
        onKeyDown?()
    }
}

@MainActor
private final class BrowserWindowDepartureProbe: NSView {
    var windowDepartures = 0

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { windowDepartures += 1 }
    }
}

@MainActor
private final class BrowserOutOfSightRenderingProbe: NSView, BrowserNativePageSurfaceLifecycle {
    var windowDepartures = 0
    var keepsRenderingOutOfSight = false {
        didSet { BrowserWebHostView.keepsRenderingOutOfSightDidChange(for: self) }
    }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { windowDepartures += 1 }
    }

    func didAttach(to host: BrowserWebHostView) {}
    func willDetach(from host: BrowserWebHostView) {}
}

@MainActor
private final class BrowserHeldPageProbe: NSView, BrowserNativePageSurfaceLifecycle {
    var holdsReplacedPageUntilDrawn: Bool { true }

    func didAttach(to host: BrowserWebHostView) {}
    func willDetach(from host: BrowserWebHostView) {}
}

private struct FocusHostSetup {
    let window: NSWindow
    let host: BrowserWebHostView
    let webView: WKWebView
    let controller: BrowserWebFocusRestorationController
}
