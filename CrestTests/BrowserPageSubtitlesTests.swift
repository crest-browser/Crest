import AppKit
import MediaAccessibility
import Testing
import WebKit

@testable import Crest

@MainActor
@Suite("Page Subtitles")
struct BrowserPageSubtitlesTests {
    private typealias Run = BrowserPageSubtitleText.Run
    private typealias Color = BrowserPageSubtitleText.Color
    private typealias Foreground = BrowserPictureInPictureSubtitleView.Foreground

    // MARK: - Decoding

    @Test("The bridge's runs decode with their colours and styles")
    func decodesRuns() throws {
        let body: [String: Any] = [
            "lines": [
                [
                    [
                        "text": "...station zone.", "color": "rgb(238, 238, 238)", "italic": false, "bold": false,
                        "underline": false,
                    ]
                ],
                [
                    [
                        "text": "Seemingly, ", "color": "rgba(0, 255, 255, 0.5)", "italic": true, "bold": false,
                        "underline": false,
                    ],
                    ["text": "a mall.", "color": NSNull(), "italic": false, "bold": true, "underline": true],
                ],
            ]
        ]

        let text = try #require(BrowserPageSubtitlesChanged(body: body)).text

        #expect(
            text.lines == [
                [Run(text: "...station zone.", color: Color(red: 238, green: 238, blue: 238))],
                [
                    Run(text: "Seemingly, ", color: Color(red: 0, green: 255, blue: 255, alpha: 0.5), italic: true),
                    Run(text: "a mall.", bold: true, underline: true),
                ],
            ])
        #expect(text.plainText == "...station zone.\nSeemingly, a mall.")
    }

    @Test("A plain string decodes as unstyled lines, and an empty one as none")
    func decodesPlainString() throws {
        let text = try #require(BrowserPageSubtitlesChanged(body: "first\n\nsecond")).text

        #expect(text.lines == [[Run(text: "first")], [Run(text: "second")]])
        #expect(try #require(BrowserPageSubtitlesChanged(body: "")).text.isEmpty)
        #expect(try #require(BrowserPageSubtitlesChanged(body: ["lines": [[String: Any]]()])).text.isEmpty)
    }

    @Test("Any other body is not a report")
    func rejectsOtherBodies() {
        #expect(BrowserPageSubtitlesChanged(body: 42) == nil)
        #expect(BrowserPageSubtitlesChanged(body: ["text": "loose"]) == nil)
        #expect(BrowserPageSubtitlesChanged(body: ["lines": "flat"]) == nil)
        #expect(BrowserPageSubtitlesChanged(body: ["lines": [[["color": "rgb(1, 2, 3)"]]]]) == nil)
    }

    @Test("Empty runs and the lines they leave empty are dropped")
    func dropsEmptyRuns() {
        let text = BrowserPageSubtitleText(lines: [
            [Run(text: ""), Run(text: "kept"), Run(text: "")],
            [Run(text: "")],
            [],
        ])

        #expect(text.lines == [[Run(text: "kept")]])
    }

    // MARK: - Colours

    @Test("Only strict rgb() and rgba() colours parse")
    func parsesColours() {
        #expect(Color(css: "rgb(0, 255, 255)") == Color(red: 0, green: 255, blue: 255))
        #expect(Color(css: "rgb(1,2,3)") == Color(red: 1, green: 2, blue: 3))
        #expect(Color(css: "rgba(8, 8, 8, 0.75)") == Color(red: 8, green: 8, blue: 8, alpha: 0.75))
        #expect(Color(css: "rgba(8, 8, 8, 1)") == Color(red: 8, green: 8, blue: 8, alpha: 1))
        #expect(Color(css: "rgba(0, 0, 0, 0)") == Color(red: 0, green: 0, blue: 0, alpha: 0))
        for invalid in [
            "", "#00ffff", "cyan", "rgb(256, 0, 0)", "rgb(-1, 0, 0)", "rgb(1.5, 0, 0)", "rgb(1, 2)",
            "rgb(1, 2, 3, 0.5)", "rgba(1, 2, 3)", "rgba(1, 2, 3, 1.5)", "rgba(1, 2, 3, 1e0)", "rgb(10% 0 0)",
            "color(srgb 1 0 0)", "rgb(1, 2, 3", "rgba(0, 0, 0, 1.)", "rgb(1,\u{00A0}2, 3)",
        ] {
            #expect(Color(css: invalid) == nil, "\(invalid)")
        }
    }

    @Test("A run whose colour does not parse keeps its text with no colour")
    func dropsBadColour() throws {
        let text = try #require(
            BrowserPageSubtitlesChanged(body: ["lines": [[["text": "hello", "color": "hsl(0, 100%, 50%)"]]]])
        ).text

        #expect(text.lines == [[Run(text: "hello")]])
    }

    // MARK: - Caps

    @Test("Text stops at 500 UTF-16 units without splitting a surrogate pair")
    func capsLength() {
        let text = BrowserPageSubtitleText(lines: [
            [Run(text: String(repeating: "x", count: 499) + "😀tail")],
            [Run(text: "dropped")],
        ])

        #expect(text.lines == [[Run(text: String(repeating: "x", count: 499))]])

        let exact = BrowserPageSubtitleText(lines: [
            [Run(text: String(repeating: "x", count: 498) + "😀")], [Run(text: "dropped")],
        ])
        #expect(exact.plainText.utf16.count == 500)
        #expect(exact.lines.count == 1)
    }

    @Test("Runs stop at 64")
    func capsRuns() {
        let runs = (0..<70).map { Run(text: "w\($0)", bold: $0.isMultiple(of: 2)) }
        let text = BrowserPageSubtitleText(lines: [Array(runs.prefix(40)), Array(runs.suffix(30))])

        #expect(text.lines.map(\.count) == [40, 24])
    }

    // MARK: - Precedence

    @Test("The style wins only where it uses its value and is customized")
    func contentWins() {
        #expect(Foreground.contentWins(.useContentIfAvailable, isCustomized: false))
        #expect(Foreground.contentWins(.useContentIfAvailable, isCustomized: true))
        #expect(Foreground.contentWins(.useValue, isCustomized: false))
        #expect(!Foreground.contentWins(.useValue, isCustomized: true))
    }

    @Test("A run takes the page's colour and alpha where each wins")
    func resolvesForeground() throws {
        let red = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
        let cyan = Color(red: 0, green: 255, blue: 255, alpha: 0.5)
        func style(colour: MACaptionAppearanceBehavior, opacity: MACaptionAppearanceBehavior) -> Foreground {
            Foreground(color: red, opacity: 0.8, colorBehavior: colour, opacityBehavior: opacity, isCustomized: true)
        }

        let page = try components(
            style(colour: .useContentIfAvailable, opacity: .useContentIfAvailable).color(for: cyan))
        #expect(page == [0, 1, 1, 0.5])
        let system = try components(style(colour: .useValue, opacity: .useValue).color(for: cyan))
        #expect(system == [1, 0, 0, 0.8])
        let mixed = try components(style(colour: .useValue, opacity: .useContentIfAvailable).color(for: cyan))
        #expect(mixed == [1, 0, 0, 0.5])
        let unstyled = try components(
            style(colour: .useContentIfAvailable, opacity: .useContentIfAvailable).color(for: nil))
        #expect(unstyled == [1, 0, 0, 0.8])
    }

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
        #expect(try await page.eventually { page.lastColor == Color(red: 255, green: 255, blue: 0) })

        try await page.run(#"document.querySelector(".ytp-caption-segment").style.color = "rgb(0, 255, 255)";"#)

        #expect(try await page.eventually { page.lastColor == Color(red: 0, green: 255, blue: 255) })
    }

    private func components(_ color: NSColor) throws -> [CGFloat] {
        let srgb = try #require(color.usingColorSpace(.sRGB))
        return [srgb.redComponent, srgb.greenComponent, srgb.blueComponent, srgb.alphaComponent]
            .map { ($0 * 1000).rounded() / 1000 }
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
