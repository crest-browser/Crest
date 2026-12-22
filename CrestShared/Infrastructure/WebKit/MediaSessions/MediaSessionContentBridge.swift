import Foundation
import WebKit

@MainActor
enum BrowserMediaSessionContentBridge {
    static let messageHandlerName = "crestMediaSession"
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

    static let source = BrowserPageScript(
        "media-session",
        values: [
            "/*__CREST_MEDIA_PLAYER_POLICY__*/": BrowserPageScript.mediaPlayerPolicy.source,
            "__CREST_MAXIMUM_ARTWORK_SOURCE_CHARACTERS__":
                "\(BrowserMediaSessionPageEventDecoder.maximumArtworkSourceCharacters)",
            "__CREST_MAXIMUM_OVERSIZE_ARTWORK_PIXEL_SIZE__":
                "\(BrowserMediaSessionPageEventDecoder.maximumOversizeArtworkPixelSize)",
            "__CREST_MAXIMUM_ARTWORK_BYTES__": "\(BrowserMediaSessionPageEventDecoder.maximumArtworkBytes)",
            "__CREST_MAXIMUM_ARTWORK_INPUT_BYTES__": "\(BrowserMediaSessionPageEventDecoder.maximumArtworkInputBytes)",
            "__CREST_MAXIMUM_ARTWORK_DATA_URL_CHARACTERS__":
                "\(BrowserMediaSessionPageEventDecoder.maximumArtworkDataURLCharacters)",
        ]
    ).source
}
