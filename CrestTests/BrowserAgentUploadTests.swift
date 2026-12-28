import CryptoKit
import WebKit
import XCTest

@testable import Crest

/// An agent's files reach a page only when the page asks for files because of
/// the agent's own call. The page gets nothing otherwise, and is left with its
/// own functions, so every other picker still goes to the person.
@MainActor
final class BrowserAgentUploadTests: XCTestCase {
    // MARK: - Types

    private struct Received: Decodable, Equatable {
        let from: String
        let names: [String]
        let digest: String
    }

    // MARK: - Static Variables

    private static let uploadDocument = """
        <!doctype html>
        <script>
          window.received = [];
          const native = HTMLElement.prototype.click;
          const take = async (from, input) => {
            const files = [...input.files];
            const digest = files.length ? await crypto.subtle.digest("SHA-256", await files[0].arrayBuffer()) : new ArrayBuffer(0);
            received.push({ from, names: files.map((file) => file.name),
              digest: [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, "0")).join("") });
          };
          const make = (from) => {
            const input = document.createElement("input");
            input.type = "file";
            input.onchange = () => take(from, input);
            return input;
          };
          const untouched = () => HTMLElement.prototype.click === native
            && !Object.getOwnPropertyNames(window).some((name) => name.startsWith("__crestUpload"));
        </script>
        <input type="file" aria-label="Plain" onclick="this.value = ''" onchange="take('plain', this)">
        <div style="display: contents"><button onclick="make('detached').click()">Detached</button></div>
        <button onclick="make('dispatched').dispatchEvent(new MouseEvent('click'))">Dispatched</button>
        <button onclick="setTimeout(() => several.click(), 300)">Several</button>
        <input id="several" type="file" multiple hidden onchange="take('several', this)">
        <button onclick="folder.click()">Folder</button>
        <input id="folder" type="file" webkitdirectory hidden>
        <button>Nothing</button>
        """

    // MARK: - Variables

    private var folder = URL(fileURLWithPath: "/")

    // MARK: - Actions - Lifecycle

    override func setUp() async throws {
        executionTimeAllowance = 60
        folder = FileManager.default.temporaryDirectory.appending(path: "crest-uploads-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try FileManager.default.removeItem(at: folder)
    }

    // MARK: - Actions - Agents

    /// Every way a page opens its picker is answered, and a file larger than
    /// one piece arrives byte for byte.
    func testAPageThatAsksForFilesGetsTheAgents() async throws {
        let (fixture, page, tab) = try await openUploadPage()
        var bytes = Data(count: 7_340_033)
        for index in stride(from: 0, to: bytes.count, by: 97) { bytes[index] = UInt8(truncatingIfNeeded: index / 97) }
        let large = try file(named: "large \"shot\" 🏝.png", bytes)
        let small = try file(named: "small.txt", Data("hello".utf8))

        for (control, from) in [("Plain", "plain"), ("Detached", "detached"), ("Dispatched", "dispatched")] {
            try await upload([large], to: control, tab, fixture)
            let received = try await lastReceived(in: page, count: 1)
            XCTAssertEqual(
                received, Received(from: from, names: [large.lastPathComponent], digest: Self.digest(of: bytes)))
        }
        try await upload([small, large], to: "Several", tab, fixture)
        let several = try await lastReceived(in: page, count: 1)
        XCTAssertEqual(several.names, ["small.txt", large.lastPathComponent])
        XCTAssertEqual(several.digest, Self.digest(of: Data("hello".utf8)))
        let untouched = try await isUntouched(page)
        XCTAssertTrue(untouched)
        let activity = try XCTUnwrap(fixture.core.state.agentSessions.first?.activity.last)
        XCTAssertTrue(activity.subject.contains("small.txt"), activity.subject)
    }

    /// A call the page did not answer with a picker for these files gives it
    /// nothing and leaves nothing waiting.
    func testAnUploadThePageCannotTakeLeavesItAsItWas() async throws {
        let (fixture, page, tab) = try await openUploadPage()
        let first = try file(named: "first.txt", Data("1".utf8))
        let second = try file(named: "second.txt", Data("2".utf8))
        await assertRefused([first], to: "Nothing", tab, fixture, "didn’t ask for a file")
        await assertRefused([first], to: "Folder", tab, fixture, "folder")
        await assertRefused([first, second], to: "Plain", tab, fixture, "one file")
        await assertRefused([folder], to: "Plain", tab, fixture, "isn’t a file")
        await assertRefused([folder.appending(path: "missing.txt")], to: "Plain", tab, fixture, "missing.txt")
        let received = try await page.webView.evaluateJavaScript("received.length") as? Int
        XCTAssertEqual(received, 0)
        let untouched = try await isUntouched(page)
        XCTAssertTrue(untouched)
    }

    // MARK: - Mutators

    private func openUploadPage() async throws -> (BrowserAgentFixture, BrowserPage, [String: AgentJSON]) {
        let fixture = try BrowserAgentFixture()
        let address = try XCTUnwrap(URL(string: "https://upload.crest.test/"))
        let opening = try await fixture.invoke(
            "open_tab", ["space": .string(fixture.space.id.uuidString), "url": .string(address.absoluteString)])
        let tabID = try XCTUnwrap(opening["tab"]?["id"]?.string.flatMap(UUID.init(uuidString:)))
        let page = try fixture.page(for: tabID)
        page.webView.loadSimulatedRequest(URLRequest(url: address), responseHTML: Self.uploadDocument)
        try await waitUntil("the upload page") {
            let shown = try? await page.webView.evaluateJavaScript("window.received !== undefined")
            return shown as? Bool == true && !page.live.isLoading
        }
        return (fixture, page, ["tab": .string(tabID.uuidString)])
    }

    private func file(named name: String, _ bytes: Data) throws -> URL {
        let url = folder.appending(path: name)
        try bytes.write(to: url)
        return url
    }

    private func upload(
        _ files: [URL], to control: String, _ tab: [String: AgentJSON], _ fixture: BrowserAgentFixture
    ) async throws {
        let outline = try await fixture.message("take_snapshot", tab)
        let marker = "\"\(control)\" [uid="
        let start = try XCTUnwrap(outline.range(of: marker)?.upperBound, outline)
        let end = try XCTUnwrap(outline[start...].firstIndex(of: "]"))
        _ = try await fixture.message(
            "upload_file",
            tab.merging([
                "uid": .string(String(outline[start..<end])), "paths": .array(files.map { .string($0.path) }),
            ]) { $1 })
    }

    private func assertRefused(
        _ files: [URL], to control: String, _ tab: [String: AgentJSON], _ fixture: BrowserAgentFixture,
        _ reason: String, line: UInt = #line
    ) async {
        do {
            try await upload(files, to: control, tab, fixture)
            XCTFail("\(control) should refuse the files.", line: line)
        } catch let failure as BrowserAgentFailure {
            XCTAssertTrue(failure.message.contains(reason), failure.message, line: line)
        } catch {
            XCTFail("\(error)", line: line)
        }
    }

    /// Takes what the page received since the last time.
    private func lastReceived(in page: BrowserPage, count: Int) async throws -> Received {
        try await waitUntil("the page's files") {
            try await page.webView.evaluateJavaScript("received.length") as? Int == count
        }
        let json = try await page.webView.evaluateJavaScript("JSON.stringify(received.pop())") as? String
        return try JSONDecoder().decode(Received.self, from: Data(XCTUnwrap(json).utf8))
    }

    private func isUntouched(_ page: BrowserPage) async throws -> Bool {
        try await page.webView.evaluateJavaScript("untouched()") as? Bool == true
    }

    private static func digest(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
