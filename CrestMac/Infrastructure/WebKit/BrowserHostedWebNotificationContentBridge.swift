import Foundation
import WebKit

/// Supplies the foreground Notifications API that public embedded WebKit does
/// not host itself. The bridge runs only in the main frame and native code
/// validates the frame, origin, Space decision, and system authorization again
/// before acting on any message.
@MainActor
enum BrowserHostedWebNotificationContentBridge {
    static let messageHandlerName = "crestHostedNotifications"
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

    static let source = BrowserPageScript("hosted-notifications").source
}
