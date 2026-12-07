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

    /// A pinned page two Spaces of a group share, which keeps rendering out
    /// of sight, waits in the window out of sight when the host on screen
    /// lets go, rather than going to the other Space's host the window does
    /// not draw, and shows there once the window draws that host. A host
    /// leaving the window without being hidden first parks it in the window.
    func testSharedPageRenderingOutOfSightWaitsForAHostTheWindowDraws() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = root
        let frame = try XCTUnwrap(root.superview)
        let hiddenSpace = NSView(frame: root.bounds)
        hiddenSpace.isHidden = true
        let shownSpace = NSView(frame: root.bounds)
        root.addSubview(hiddenSpace)
        root.addSubview(shownSpace)
        let page = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let hiddenHost = BrowserWebHostView(frame: root.bounds)
        hiddenSpace.addSubview(hiddenHost)
        let shownHost = BrowserWebHostView(frame: root.bounds)
        shownSpace.addSubview(shownHost)
        hiddenHost.attach(page)
        shownHost.attach(page)
        XCTAssertTrue(page.superview === shownHost)

        page.keepsRenderingOutOfSight = true
        shownHost.detach()

        XCTAssertTrue(page.window === window)
        XCTAssertFalse(page.isDescendant(of: hiddenSpace))
        XCTAssertEqual(page.alphaValue, 0)
        XCTAssertTrue(page.superview?.superview === frame)

        hiddenSpace.isHidden = false

        XCTAssertTrue(page.superview === hiddenHost)
        XCTAssertEqual(page.alphaValue, 1)
        XCTAssertEqual(page.windowDepartures, 0)

        // A host taken out of the window before SwiftUI dismantles it, as an
        // evicted Space's host is, takes the page out with it; the page is
        // parked in the window at once rather than left out of it, and stays
        // parked as the host is dismantled.
        let leaving = BrowserWebHostView(frame: root.bounds)
        shownSpace.addSubview(leaving)
        leaving.attach(page)
        hiddenSpace.isHidden = true
        leaving.removeFromSuperview()

        XCTAssertTrue(page.window === window)
        XCTAssertTrue(BrowserWebHostView.isParkedOutOfSight(page))
        leaving.dismantle()

        XCTAssertTrue(BrowserWebHostView.isParkedOutOfSight(page))
        XCTAssertFalse(page.isDescendant(of: hiddenSpace))
        XCTAssertTrue(page.superview?.superview === frame)
        XCTAssertEqual(page.alphaValue, 0)
        page.keepsRenderingOutOfSight = false
        hiddenHost.detach()
    }

    /// A host the window does not draw, as one a hidden Space places, never
    /// takes a page that keeps rendering out of sight from where it renders:
    /// a host the window draws, or the wait for the host replacing a
    /// dismantled one. WebKit stops drawing a page in a hidden view. A page
    /// nothing holds waits parked, and comes to the host once the window
    /// draws it. An older claim the window draws never takes it back either,
    /// nor does a newer claim coming into view while the host showing it is
    /// drawn and still claims it.
    func testHiddenHostLeavesAPageRenderingOutOfSightWhereItRenders() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = root
        let frame = try XCTUnwrap(root.superview)
        let hiddenSpace = NSView(frame: root.bounds)
        hiddenSpace.isHidden = true
        root.addSubview(hiddenSpace)
        let page = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let older = BrowserWebHostView(frame: root.bounds)
        root.addSubview(older)
        older.attach(page)
        let shown = BrowserWebHostView(frame: root.bounds)
        root.addSubview(shown)
        shown.attach(page)
        page.keepsRenderingOutOfSight = true

        older.attach(page)
        XCTAssertTrue(page.superview === shown)
        older.detach()

        let joining = BrowserWebHostView(frame: root.bounds)
        joining.attach(page)
        hiddenSpace.addSubview(joining)
        let placed = BrowserWebHostView(frame: root.bounds)
        hiddenSpace.addSubview(placed)
        placed.attach(page)

        XCTAssertTrue(page.superview === shown)
        XCTAssertEqual(page.alphaValue, 1)

        shown.dismantle()
        let later = BrowserWebHostView(frame: root.bounds)
        later.attach(page)
        hiddenSpace.addSubview(later)

        XCTAssertFalse(page.isDescendant(of: hiddenSpace))
        XCTAssertTrue(page.superview?.superview === frame)
        XCTAssertEqual(page.alphaValue, 0)
        XCTAssertEqual(page.windowDepartures, 0)

        // A page that has left the window, as one whose window closed, is
        // parked rather than shown in a hidden host, whether the host claims
        // it in the window or claimed it before joining the window.
        let awaiting = BrowserWebHostView(frame: root.bounds)
        awaiting.attach(page)
        page.removeFromSuperview()
        hiddenSpace.addSubview(awaiting)

        XCTAssertFalse(page.isDescendant(of: hiddenSpace))
        XCTAssertTrue(page.superview?.superview === frame)
        XCTAssertTrue(BrowserWebHostView.isParkedOutOfSight(page))

        page.removeFromSuperview()
        let unattached = BrowserWebHostView(frame: root.bounds)
        hiddenSpace.addSubview(unattached)
        unattached.attach(page)

        XCTAssertFalse(page.isDescendant(of: hiddenSpace))
        XCTAssertTrue(page.superview?.superview === frame)
        XCTAssertTrue(BrowserWebHostView.isParkedOutOfSight(page))

        joining.detach()
        placed.detach()
        later.detach()
        awaiting.detach()
        hiddenSpace.isHidden = false

        XCTAssertTrue(page.superview === unattached)
        XCTAssertEqual(page.alphaValue, 1)
        page.keepsRenderingOutOfSight = false
        unattached.detach()

        // A host outside any window shows a page outside any window, and
        // parks it once it joins the window under a hidden view.
        page.keepsRenderingOutOfSight = true
        let windowless = BrowserWebHostView(frame: root.bounds)
        windowless.attach(page)
        XCTAssertTrue(page.superview === windowless)
        hiddenSpace.isHidden = true
        hiddenSpace.addSubview(windowless)

        XCTAssertTrue(page.window === window)
        XCTAssertFalse(page.isDescendant(of: hiddenSpace))
        XCTAssertTrue(BrowserWebHostView.isParkedOutOfSight(page))
        page.keepsRenderingOutOfSight = false
        windowless.detach()

        let drawnPage = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let showing = BrowserWebHostView(frame: root.bounds)
        root.addSubview(showing)
        showing.attach(drawnPage)
        drawnPage.keepsRenderingOutOfSight = true
        let newerSpace = NSView(frame: root.bounds)
        newerSpace.isHidden = true
        root.addSubview(newerSpace)
        let newer = BrowserWebHostView(frame: root.bounds)
        newerSpace.addSubview(newer)
        newer.attach(drawnPage)

        XCTAssertTrue(drawnPage.superview === showing)

        newerSpace.isHidden = false

        XCTAssertTrue(drawnPage.superview === showing)

        showing.detach()

        XCTAssertTrue(drawnPage.superview === newer)
        XCTAssertEqual(drawnPage.windowDepartures, 0)
        drawnPage.keepsRenderingOutOfSight = false
        newer.detach()
    }

    /// A host the window does not draw that claims a page during the wait
    /// for the host replacing a dismantled one takes it the moment the window
    /// draws it, with the focus of the host that let it go, though a stale
    /// update cleared its own. It takes that focus too when the page stops
    /// rendering out of sight while parked.
    func testHiddenHostShownDuringTheWaitTakesThePageWithItsFocus() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = root
        let hiddenSpace = NSView(frame: root.bounds)
        hiddenSpace.isHidden = true
        root.addSubview(hiddenSpace)
        let page = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let controller = BrowserWebFocusRestorationController(webView: page)
        let hiddenHost = BrowserWebHostView(frame: root.bounds)
        hiddenSpace.addSubview(hiddenHost)
        hiddenHost.attach(page)
        let shown = BrowserWebHostView(frame: root.bounds)
        root.addSubview(shown)
        shown.attach(page, focusRestoration: controller)
        page.keepsRenderingOutOfSight = true

        shown.dismantle()
        hiddenHost.attach(page)

        XCTAssertTrue(page.window === window)
        XCTAssertFalse(BrowserWebHostView.isParkedOutOfSight(page))
        XCTAssertNil(hiddenHost.focusRestoration)

        hiddenSpace.isHidden = false

        XCTAssertTrue(page.superview === hiddenHost)
        XCTAssertEqual(page.alphaValue, 1)
        XCTAssertTrue(hiddenHost.focusRestoration === controller)
        XCTAssertEqual(page.windowDepartures, 0)
        page.keepsRenderingOutOfSight = false
        hiddenHost.detach()

        hiddenSpace.isHidden = true
        shown.attach(page, focusRestoration: controller)
        page.keepsRenderingOutOfSight = true
        hiddenHost.attach(page)
        shown.detach()
        XCTAssertTrue(BrowserWebHostView.isParkedOutOfSight(page))
        hiddenHost.attach(page)
        XCTAssertNil(hiddenHost.focusRestoration)

        page.keepsRenderingOutOfSight = false

        XCTAssertTrue(page.superview === hiddenHost)
        XCTAssertTrue(hiddenHost.focusRestoration === controller)
        hiddenHost.detach()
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

    /// A dismantled host's page that keeps rendering out of sight, whose
    /// other claim is in a Space the window does not show, keeps the keyboard
    /// while it waits for a host to take the dismantled one's place, and is
    /// parked out of sight without it once none the window draws does.
    func testDismantledPageRenderingOutOfSightKeepsTheKeyboardWhileItWaits() async throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = root
        let frame = try XCTUnwrap(root.superview)
        let hiddenSpace = NSView(frame: root.bounds)
        hiddenSpace.isHidden = true
        root.addSubview(hiddenSpace)
        let page = BrowserOutOfSightRenderingProbe(frame: root.bounds)
        let hiddenHost = BrowserWebHostView(frame: root.bounds)
        hiddenSpace.addSubview(hiddenHost)
        hiddenHost.attach(page)
        let shown = BrowserWebHostView(frame: root.bounds)
        root.addSubview(shown)
        shown.attach(page)
        XCTAssertTrue(window.makeFirstResponder(page))
        page.keepsRenderingOutOfSight = true

        shown.dismantle()

        XCTAssertTrue(window.firstResponder === page)
        XCTAssertTrue(page.superview?.superview === frame)

        // The page is parked once the wait for a host to take the dismantled
        // one's place ends.
        let deadline = ContinuousClock.now + .seconds(2)
        while !BrowserWebHostView.isParkedOutOfSight(page), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        XCTAssertTrue(BrowserWebHostView.isParkedOutOfSight(page))
        XCTAssertFalse(window.firstResponder === page)
        XCTAssertFalse(page.isDescendant(of: hiddenSpace))
        XCTAssertTrue(page.superview?.superview === frame)
        XCTAssertEqual(page.windowDepartures, 0)

        hiddenSpace.isHidden = false

        XCTAssertTrue(page.superview === hiddenHost)
        page.keepsRenderingOutOfSight = false
        hiddenHost.detach()
    }

    /// A page view kept for the host SwiftUI puts in place of a dismantled
    /// one, which leaves its window some other way before that host shows it,
    /// as a tab closed at once does, leaves nothing of its keep behind.
    func testKeptPageLeavingItsWindowDirectlyLeavesNothingBehind() async throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480), styleMask: [.titled], backing: .buffered,
            defer: true)
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        window.contentView = root
        let frame = try XCTUnwrap(root.superview)
        let page = BrowserWindowDepartureProbe(frame: root.bounds)
        let host = BrowserWebHostView(frame: root.bounds)
        root.addSubview(host)
        host.attach(page)

        host.dismantle()

        XCTAssertTrue(page.window === window)
        XCTAssertEqual(page.alphaValue, 0)
        let container = try XCTUnwrap(page.superview)
        XCTAssertTrue(container.superview === frame)

        page.removeFromSuperview()
        // The emptied container leaves on the next turn of the main actor,
        // which runs its jobs in order.
        await Task.yield()

        XCTAssertNil(page.window)
        XCTAssertEqual(page.alphaValue, 1)
        XCTAssertNil(container.superview)
        XCTAssertFalse(frame.subviews.contains { $0 === container })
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

private struct FocusHostSetup {
    let window: NSWindow
    let host: BrowserWebHostView
    let webView: WKWebView
    let controller: BrowserWebFocusRestorationController
}
