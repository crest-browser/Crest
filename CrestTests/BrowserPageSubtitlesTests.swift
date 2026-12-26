import Testing
import WebKit

@testable import Crest

@MainActor
@Suite("Page Subtitles")
struct BrowserPageSubtitlesTests {
    private typealias Color = BrowserPageSubtitleText.Color

    // MARK: - Bridge

    @Test("A floated video with no caption container keeps its tracks showing")
    func keepsTracksWithoutContainer() async throws {
        let page = try await BridgePage(captions: nil)
        try await page.float()

        #expect(try await page.trackMode(settling: true) == "showing")
    }

    @Test("A floated video's tracks hide while its caption container shows and return when it goes")
    func hidesTracksOnlyWithContainer() async throws {
        let page = try await BridgePage(captions: nil)
        try await page.float()

        try await page.run(
            """
            const container = document.createElement("div");
            container.className = "ytp-caption-window-container";
            container.innerHTML = '<div class="caption-visual-line"><span class="ytp-caption-segment">Hello</span></div>';
            document.getElementById("player").append(container);
            """)
        #expect(try await page.eventually { try await page.trackMode() == "hidden" })

        try await page.run(#"document.querySelector(".ytp-caption-window-container").remove();"#)
        #expect(try await page.eventually { try await page.trackMode() == "showing" })
    }

    @Test("A segment's new inline colour posts without a change of its text")
    func postsStyleChange() async throws {
        let page = try await BridgePage(captions: "rgb(255, 255, 0)")
        try await page.float()
        #expect(try await page.eventually { page.lastColor == Color(red: 255, green: 255, blue: 0, alpha: 1) })

        try await page.run(#"document.querySelector(".ytp-caption-segment").style.color = "rgb(0, 255, 255)";"#)

        #expect(try await page.eventually { page.lastColor == Color(red: 0, green: 255, blue: 255, alpha: 1) })
    }
}

/// A page on YouTube's host running the Page Subtitles bridge, with a player
/// whose video has one showing text track, and the bridge's messages as it
/// posts them.
@MainActor
private final class BridgePage {
    // MARK: - Static Variables

    /// The page's own track, by its label.
    private static let track =
        #"Array.from(document.getElementById("clip").textTracks).find(track => track.label === "Fixture")"#

    // MARK: - Variables

    private let webView: WKWebView
    private(set) var messages: [BrowserPageSubtitleText] = []

    var lastColor: BrowserPageSubtitleText.Color? { messages.last?.lines.first?.first?.color }

    // MARK: - Initializers

    /// Loads the page, with a caption container whose one segment has the
    /// inline colour `captions` when it is given.
    init(captions: String?) async throws {
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 600))
        let controller = webView.configuration.userContentController
        let world = BrowserPageSubtitlesContentBridge.contentWorld
        controller.add(
            BrowserScriptMessageProxy { [weak self] message in
                guard let event = BrowserPageSubtitlesChanged(body: message.body) else { return }
                self?.messages.append(event.text)
            },
            contentWorld: world, name: BrowserPageSubtitlesContentBridge.messageHandlerName)
        controller.addUserScript(
            WKUserScript(
                source: BrowserPageSubtitlesContentBridge.source, injectionTime: .atDocumentStart,
                forMainFrameOnly: false, in: world))
        let container = captions.map {
            """
            <div class="ytp-caption-window-container"><div class="caption-visual-line">\
            <span class="ytp-caption-segment" style="color: \($0)">Hello</span></div></div>
            """
        }
        webView.loadHTMLString(
            #"<div id="player"><div><video id="clip"></video></div>\#(container ?? "")</div>"#,
            baseURL: URL(string: "https://www.youtube.com/watch"))
        let loaded = try await eventually {
            try await self.evaluate(#"return document.getElementById("clip") !== null"#) as? Bool == true
        }
        try #require(loaded)
        // WebKit settles a new track's mode by the viewer's caption
        // preferences after adding it, so the track shows once that has run.
        // On YouTube's host WebKit adds a track of its own, which the tests
        // leave alone.
        try await run(#"document.getElementById("clip").addTextTrack("subtitles", "Fixture", "en");"#)
        try #require(try await trackMode(settling: true) != nil)
        try await run("\(Self.track).mode = \"showing\";")
        try #require(try await trackMode(settling: true) == "showing")
    }

    // MARK: - Actions

    /// Floats the video as WebKit reports it, through its presentation mode.
    func float() async throws {
        try await run(
            """
            const video = document.getElementById("clip");
            Object.defineProperty(video, "webkitPresentationMode", { value: "picture-in-picture" });
            video.dispatchEvent(new Event("webkitpresentationmodechanged"));
            """)
    }

    /// The video's track mode, after the events the page has queued have run
    /// when `settling`.
    func trackMode(settling: Bool = false) async throws -> String? {
        let wait = settling ? "await new Promise(resolve => setTimeout(resolve, 200));" : ""
        return try await evaluate("\(wait) return \(Self.track).mode") as? String
    }

    func run(_ script: String) async throws {
        _ = try await evaluate(script)
    }

    /// Whether `condition` holds within five seconds.
    func eventually(_ condition: () async throws -> Bool) async throws -> Bool {
        for _ in 0..<200 {
            if try await condition() { return true }
            try await Task.sleep(for: .milliseconds(25))
        }
        return false
    }

    /// Runs `script` in the bridge's content world, which sees the
    /// presentation mode `float` gives the video.
    private func evaluate(_ script: String) async throws -> Any? {
        try await webView.callAsyncJavaScript(
            script, arguments: [:], in: nil, contentWorld: BrowserPageSubtitlesContentBridge.contentWorld)
    }
}
