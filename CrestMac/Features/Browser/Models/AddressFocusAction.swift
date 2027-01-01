import AppKit

@MainActor
enum AddressFocusAction {
    /// Gives up the responder that owns focus at this selection boundary,
    /// unless it is inside `page`, the page the selection moved to.
    ///
    /// A click in an unfocused split card selects its tab and focuses the
    /// page under the pointer in one gesture, and the click reaches the page
    /// before the selection change reaches here. That focus is where the
    /// person put it: clearing it would blur the field they clicked, and an
    /// engine that keeps no record of its responder, as Chromium does not,
    /// would leave focus nowhere until they clicked again.
    ///
    /// This must remain synchronous. Deferring the clear lets SwiftUI mount the
    /// destination page first, turning an address-focus dismissal into a clear
    /// of that page's newly restored responder instead.
    static func resign(in window: NSWindow?, keepingFocusIn page: NSView? = nil) {
        guard let window else { return }
        if let page, let responder = window.firstResponder as? NSView, responder.isDescendant(of: page) {
            return
        }
        window.makeFirstResponder(nil)
    }

    /// Ends editing in a field on a Space's page, such as the Start Page's or
    /// the Settings search, before the window shows another Space.
    ///
    /// A field that ends editing waits for its input method, as a Chinese,
    /// Japanese or Korean one, and AppKit runs the run loop meanwhile. Left
    /// until SwiftUI takes the page away, that starts an update inside the
    /// one already running, which never ends.
    static func endEditingOnSpacePage(in window: NSWindow?) {
        guard let window, let editor = window.firstResponder as? NSText, editor.isFieldEditor,
            sequence(first: editor as NSView, next: \.superview).contains(where: { $0 is any SpacePageView })
        else { return }
        window.makeFirstResponder(nil)
    }
}
