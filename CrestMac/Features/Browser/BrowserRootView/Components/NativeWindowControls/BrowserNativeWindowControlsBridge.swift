import SwiftUI

struct BrowserNativeWindowControlsBridge: NSViewRepresentable {
    let isVisible: Bool
    /// The sidebar card, which carries the window's buttons while
    /// `carriesControls` says so: they keep their place on it however it
    /// moves. Nil where no sidebar card stands in the window.
    var anchor: BrowserWindowControlsAnchor?
    var carriesControls = false

    func makeNSView(context: Context) -> BrowserNativeWindowControlsHostView {
        let view = BrowserNativeWindowControlsHostView()
        view.configure(isVisible: isVisible, anchor: anchor, carriesControls: carriesControls)
        return view
    }

    func updateNSView(
        _ nsView: BrowserNativeWindowControlsHostView,
        context: Context
    ) {
        nsView.configure(isVisible: isVisible, anchor: anchor, carriesControls: carriesControls)
        nsView.applyBrowserChrome()
    }

    static func dismantleNSView(
        _ nsView: BrowserNativeWindowControlsHostView,
        coordinator: Void
    ) {
        nsView.restoreWindowChrome()
    }
}
