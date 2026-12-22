import Foundation
import WebKit

/// Observes the result of top-level document calls to WebKit's native
/// `window.open` without deciding whether a window is allowed or creating one.
/// WebKit remains the sole popup policy engine and accepted requests continue to
/// `WKUIDelegate`, where `BrowserPopupCoordinator` preserves opener semantics.
@MainActor
enum BrowserBlockedPopupContentBridge {
    static let messageHandlerName = "crestBlockedPopup"
    static let contentWorld = WKContentWorld.page

    static func install(
        in userContentController: WKUserContentController,
        receive: @escaping @MainActor (WKScriptMessage) -> Void
    ) -> BrowserScriptMessageProxy {
        let proxy = BrowserScriptMessageProxy(receive: receive)
        userContentController.add(
            proxy,
            contentWorld: contentWorld,
            name: messageHandlerName
        )
        userContentController.addUserScript(
            WKUserScript(
                source: source,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: contentWorld
            )
        )
        return proxy
    }

    /// The smallest page-world seam capable of seeing WebKit's rejected result.
    /// A `Proxy` keeps the native callable as the invocation target while
    /// forwarding every argument, receiver, return value, exception, and
    /// allowed `WindowProxy` unchanged.
    static let source = BrowserPageScript("blocked-popup").source
}
