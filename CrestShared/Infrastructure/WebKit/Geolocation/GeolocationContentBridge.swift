import Foundation
import WebKit

/// Supplies Crest's standards-shaped Geolocation API. WebKit's site decision
/// delegate does not establish the host app's Core Location authorization, so
/// Crest owns both layers and never reports a site grant that macOS or iOS
/// cannot honor.
@MainActor
enum BrowserGeolocationContentBridge {
    static let messageHandlerName = "crestGeolocation"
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
                forMainFrameOnly: false,
                in: contentWorld
            )
        )
        return proxy
    }

    static let source = BrowserPageScript("geolocation").source
}
