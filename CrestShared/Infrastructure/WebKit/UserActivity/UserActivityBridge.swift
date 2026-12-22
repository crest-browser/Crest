import WebKit

@MainActor
enum BrowserUserActivityBridge {
    static let messageHandlerName = "crestUserActivity"
    static let contentWorld = WKContentWorld.world(
        name: "com.pauldavis.crest.user-activity"
    )

    static func install(
        in userContentController: WKUserContentController,
        receive: @escaping @MainActor () -> Void
    ) -> BrowserScriptMessageProxy {
        let proxy = BrowserScriptMessageProxy { message in
            guard message.name == messageHandlerName else { return }
            receive()
        }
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

    private static let source = BrowserPageScript("user-activity").source
}
