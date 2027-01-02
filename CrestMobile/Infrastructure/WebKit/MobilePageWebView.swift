import UIKit
import WebKit

/// The web view a phone shows pages in. Above the keyboard it shows Crest's
/// form strip, when the page gives it one, in place of WebKit's own bar.
final class MobilePageWebView: WKWebView {
    // MARK: - Static Variables

    /// Brings the focused field into what the page has left of the window, if
    /// it stands outside that and fits in it.
    private static let revealFocusedField = """
        const field = document.activeElement;
        if (!field || field === document.body || !document.hasFocus()) return;
        const frame = field.getBoundingClientRect();
        if (frame.top >= 0 && frame.bottom <= innerHeight) return;
        if (frame.height >= innerHeight) return;
        const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
        field.scrollIntoView({ block: "center", behavior: still ? "auto" : "smooth" });
        """

    /// Has the page keep its size as the person taps a field, or zoom in to it
    /// as WebKit does.
    private static let fieldZoom = BrowserPageScript("field-zoom").source

    // MARK: - Variables

    /// Whether WebKit zooms the page in to a field with small text as the
    /// person taps it.
    var zoomsToFields = true {
        didSet { if oldValue != zoomsToFields { applyFieldZoom() } }
    }
    /// Whether a document of this web view may still keep its size, one the
    /// person goes back to included.
    private var heldFieldZoom = false

    /// The strip shown above the keyboard while a field is being edited, or
    /// nil for WebKit's own bar.
    var formAccessory: UIView? {
        didSet {
            guard oldValue !== formAccessory else { return }
            reloadInputViews()
        }
    }

    override var inputAccessoryView: UIView? {
        formAccessory ?? super.inputAccessoryView
    }

    /// Watches the document that just came for WebKit bringing it back to
    /// where it was left.
    private var returnObservation: NSKeyValueObservation?

    // MARK: - Initializers

    override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        NotificationCenter.default.addObserver(
            self, selector: #selector(keyboardDidShow), name: UIResponder.keyboardDidShowNotification, object: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Actions - Typing

    /// Shows a field at the end of the page that the keyboard covers. WebKit
    /// scrolls to a field before the page has made room for the keyboard, so
    /// it can't yet scroll that far.
    @objc private func keyboardDidShow() {
        guard window != nil else { return }
        callAsyncJavaScript(Self.revealFocusedField, in: nil, in: .defaultClient)
    }

    /// Tells the document whether to keep its size as the person taps a field.
    /// It does so by asking WebKit not to zoom it, which would stop the person
    /// too, so the page keeps its zoom under a WebKit that can't let them.
    private func applyFieldZoom() {
        guard !zoomsToFields || heldFieldZoom else { return }
        guard configuration.preferences.zoomEveryPageByHand(!zoomsToFields) else { return }
        heldFieldZoom = true
        callAsyncJavaScript(Self.fieldZoom, arguments: ["holds": !zoomsToFields], in: nil, in: .defaultClient)
    }

    // MARK: - Actions - Returning

    /// Gives the document that just came the person's choice about fields, and
    /// keeps one that comes back at its top clear of the bar over it.
    /// WebKit brings one back by the insets it was left under, so the first
    /// lines of one left under no bar would stand under a bar at the top.
    func documentDidCommit() {
        applyFieldZoom()
        returnObservation = scrollView.observe(\.contentOffset) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.documentMoved() }
        }
    }

    /// The first finger or trackpad to move the document, or its return, ends
    /// the watch.
    private func documentMoved() {
        guard !scrollView.isTracking, !scrollView.isDragging, !scrollView.isDecelerating else {
            returnObservation = nil
            return
        }
        let top = -scrollView.contentInset.top
        let offset = scrollView.contentOffset.y
        guard offset > top, offset <= 0, !scrollView.isScrollAnimating else { return }
        returnObservation = nil
        scrollView.contentOffset.y = top
    }
}
