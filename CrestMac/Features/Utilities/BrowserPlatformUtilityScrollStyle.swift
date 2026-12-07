import AppKit
import SwiftUI

/// The Library scrolls under AppKit's overlay scroll bar, the thin one that
/// shows while the list moves, even with a mouse connected. A bar beside the
/// rows would take their width and leave them off centre under the search
/// field and the view picker.
///
/// SwiftUI narrows a list's rows for the bar it shows, so the list shows none
/// of its own and the probe gives its scroll view the overlay bar instead.
struct BrowserPlatformUtilityScrollStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollIndicators(.never)
            .background { BrowserOverlayScrollerProbe() }
    }
}

/// A view laid behind a list, which finds the list's scroll view beside it
/// and gives it the overlay scroll bar.
private struct BrowserOverlayScrollerProbe: NSViewRepresentable {
    func makeNSView(context: Context) -> BrowserOverlayScrollerProbeView {
        BrowserOverlayScrollerProbeView()
    }

    func updateNSView(_ view: BrowserOverlayScrollerProbeView, context: Context) {
        view.connect()
    }
}

/// Behind a SwiftUI list or scroll view, its scroll view is a sibling of this
/// view with the same frame, not an ancestor. The probe looks for it from its
/// nearest ancestors, and gives the bar back whenever SwiftUI or the system
/// takes it away: SwiftUI hides it for `never`, and a change to the system's
/// preferred style resets every scroll view's.
final class BrowserOverlayScrollerProbeView: NSView {
    // MARK: - Static Variables

    /// How many ancestors the probe looks under for its scroll view.
    private static let searchDepth = 4
    /// How far apart the probe's frame and its scroll view's may lie.
    private static let frameTolerance: CGFloat = 1

    // MARK: - Variables

    private weak var scrollView: NSScrollView?
    private var styleObservations: [NSKeyValueObservation] = []
    private let wheelScroll = BrowserSidebarWheelScroll()

    /// The scroll view beside the probe, with its frame, if there is one yet.
    private var siblingScrollView: NSScrollView? {
        let frame = convert(bounds, to: nil)
        guard frame.width > 0, frame.height > 0 else { return nil }
        var ancestor = superview
        for _ in 0..<Self.searchDepth {
            guard let view = ancestor else { return nil }
            if let match = scrollView(under: view, matching: frame) { return match }
            ancestor = view.superview
        }
        return nil
    }

    // MARK: - Actions - Layout

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else {
            stopObserving()
            return
        }
        // The list joins the window in the same pass, so it is looked for
        // once the pass is done.
        DispatchQueue.main.async { [weak self] in self?.connect() }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        connect()
    }

    // MARK: - Actions - Connecting

    /// Finds the list's scroll view, if the probe has not, and gives it the
    /// overlay bar.
    func connect() {
        guard window != nil else { return }
        if scrollView == nil { scrollView = siblingScrollView }
        guard let scrollView else { return }
        Self.giveOverlayBar(to: scrollView)
        wheelScroll.attach(to: scrollView)
        guard styleObservations.isEmpty else { return }
        styleObservations = [
            scrollView.observe(\.scrollerStyle) { scrollView, _ in
                MainActor.assumeIsolated { Self.giveOverlayBar(to: scrollView) }
            },
            scrollView.observe(\.hasVerticalScroller) { scrollView, _ in
                MainActor.assumeIsolated { Self.giveOverlayBar(to: scrollView) }
            },
        ]
    }

    /// Gives `scrollView` a vertical overlay bar that shows while it moves.
    private static func giveOverlayBar(to scrollView: NSScrollView) {
        if scrollView.scrollerStyle != .overlay {
            scrollView.scrollerStyle = .overlay
        }
        if !scrollView.hasVerticalScroller {
            scrollView.hasVerticalScroller = true
        }
        scrollView.autohidesScrollers = true
    }

    private func scrollView(under view: NSView, matching frame: CGRect) -> NSScrollView? {
        for subview in view.subviews where subview !== self {
            guard let scrollView = subview as? NSScrollView else {
                if let match = scrollView(under: subview, matching: frame) { return match }
                continue
            }
            let placed = scrollView.convert(scrollView.bounds, to: nil)
            if abs(placed.minX - frame.minX) <= Self.frameTolerance,
                abs(placed.minY - frame.minY) <= Self.frameTolerance,
                abs(placed.width - frame.width) <= Self.frameTolerance,
                abs(placed.height - frame.height) <= Self.frameTolerance
            {
                return scrollView
            }
        }
        return nil
    }

    // MARK: - Mutators

    private func stopObserving() {
        wheelScroll.detach()
        for observation in styleObservations { observation.invalidate() }
        styleObservations = []
    }
}
