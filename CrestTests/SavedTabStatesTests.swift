import Foundation
import WebKit
import XCTest

@testable import Crest

/// What versions of Crest before the core kept tabs' histories left on disk
/// reaches the core, and nothing of it is lost on the way.
@MainActor
final class SavedTabStatesTests: XCTestCase {
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appending(
            path: UUID().uuidString, directoryHint: .isDirectory)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testAnEarlierVersionsHistoryBringsItsTabBackAndThenItsFileGoes() async throws {
        let first = try XCTUnwrap(URL(string: "https://state.crest.test/one"))
        let second = try XCTUnwrap(URL(string: "https://state.crest.test/two"))
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 640, height: 480))
        try await load(first, in: webView)
        try await load(second, in: webView)
        let state = try XCTUnwrap(webView.interactionState as? Data)

        let tab = TabState.Seed(title: "Two", url: second, placement: .current)
        let space = SpaceState.Seed(name: "Work", symbol: "circle", accent: .indigo, tabs: [tab])
        let harness = try BrowserStoredSessionHarness(seed: SessionState.Seed(spaces: [space]))
        harness.core.engines.register(WebKitEngineBinding(), isDefault: true)
        let file = try keep(frame(state: state, url: second), tabID: tab.id, profileID: space.profileID)

        await SavedTabStates(directory: directory).handOver(to: harness.store)?.value

        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        let pool = BrowserPagePool(browser: harness.store, usesEphemeralWebsiteDataStores: true)
        harness.store.selectTab(tab.id)
        pool.select()
        let page = try XCTUnwrap(pool.activePage)
        XCTAssertEqual(page.webView.url, second)
        XCTAssertEqual(page.webView.backForwardList.backList.map(\.url), [first])
        pool.reconcile(validTabIDs: [])
    }

    func testTheFilesStayWhileTheCoreKeepsNothingOnDisk() async throws {
        let url = try XCTUnwrap(URL(string: "https://state.crest.test/one"))
        let tab = TabState.Seed(title: "One", url: url, placement: .current)
        let space = SpaceState.Seed(name: "Work", symbol: "circle", accent: .indigo, tabs: [tab])
        let browser = BrowserStore.hostingPages(SessionState.Seed(spaces: [space]))
        let file = try keep(frame(state: Data("session".utf8), url: url), tabID: tab.id, profileID: space.profileID)

        await SavedTabStates(directory: directory).handOver(to: browser)?.value

        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
    }

    func testEngineStateKeepsChromiumAcrossVersionsButRejectsOtherEnginesAndWebKitBuilds() throws {
        let payload = Data("opaque engine history".utf8)
        let chromium = try XCTUnwrap(
            BrowserEngineInteractionState(
                engine: .chromium, version: "1", payload: payload
            ).encoded())
        let webkit = try XCTUnwrap(
            BrowserEngineInteractionState(
                engine: .webKit, version: "os-1", payload: payload
            ).encoded())

        XCTAssertEqual(BrowserEngineInteractionState.payload(chromium, engine: .chromium, version: "1"), payload)
        XCTAssertEqual(
            BrowserEngineInteractionState.payload(chromium, engine: .chromium, version: "2"), payload,
            "Chromium reads back history another version of it saved, so an engine update keeps it.")
        XCTAssertEqual(BrowserEngineInteractionState.payload(webkit, engine: .webKit, version: "os-1"), payload)
        XCTAssertNil(BrowserEngineInteractionState.payload(webkit, engine: .webKit, version: "os-2"))
        XCTAssertNil(BrowserEngineInteractionState.payload(chromium, engine: .webKit, version: "1"))
        XCTAssertNil(BrowserEngineInteractionState.payload(webkit, engine: .chromium, version: "os-1"))
        XCTAssertNil(BrowserEngineInteractionState.payload(chromium.dropLast(), engine: .chromium, version: "1"))
        XCTAssertNil(BrowserEngineInteractionState.payload(chromium.dropLast(), engine: .webKit, version: "1"))
        XCTAssertNil(BrowserEngineInteractionState.payload(payload, engine: .webKit, version: "os-1"))
        XCTAssertNil(BrowserEngineInteractionState.payload(payload, engine: .chromium, version: "1"))
        XCTAssertNil(BrowserEngineInteractionState(engine: .chromium, version: "1", payload: Data()).encoded())
    }

    func testEveryLayoutCrestWroteStillReads() throws {
        let url = try XCTUnwrap(URL(string: "https://example.com/"))
        let state = Data("session".utf8)
        let history = Data("history".utf8)
        let current = try XCTUnwrap(SavedTabState(frame(state: state, url: url, history: history)))
        let earlier = try XCTUnwrap(SavedTabState(frame(state: state, url: url, format: 1)))
        let historyOnly = try XCTUnwrap(SavedTabState(frame(state: Data(), url: url, history: history)))
        let olderSystem = try XCTUnwrap(SavedTabState(frame(state: state, url: url, history: history, build: "older")))
        let chromium = try XCTUnwrap(
            BrowserEngineInteractionState(engine: .chromium, version: "1", payload: state).encoded())
        let otherEngine = try XCTUnwrap(SavedTabState(frame(state: chromium, url: url, build: "older")))

        XCTAssertEqual(current.url, url)
        XCTAssertEqual(current.history, history)
        XCTAssertEqual(
            current.engineState.flatMap {
                BrowserEngineInteractionState.payload(
                    $0.state, engine: .webKit, version: BrowserEngineInteractionState.webKitVersion)
            }, state)
        XCTAssertNil(earlier.history)
        XCTAssertNotNil(earlier.engineState)
        XCTAssertEqual(historyOnly.history, history)
        XCTAssertNil(historyOnly.engineState)
        XCTAssertEqual(olderSystem.history, history)
        XCTAssertNil(olderSystem.engineState, "WebKit reads back only what its own build wrote.")
        XCTAssertEqual(otherEngine.engineState?.engine, .chromium)
        XCTAssertEqual(otherEngine.engineState?.state, state)
    }

    func testUnframedOrTruncatedDataReadsAsNothing() throws {
        let frame = frame(state: Data("session".utf8), url: try XCTUnwrap(URL(string: "https://example.com/")))

        XCTAssertNil(SavedTabState(Data()))
        XCTAssertNil(SavedTabState(Data("not a frame at all".utf8)))
        XCTAssertNil(SavedTabState(frame.prefix(8)))
        XCTAssertNil(SavedTabState(frame.prefix(20)), "A header promising more bytes than the file holds is refused.")
    }

    // MARK: - Fixtures

    /// A tab's file as an earlier version of Crest wrote it.
    private func frame(
        state: Data, url: URL, history: Data? = nil, format: UInt16 = 2,
        build: String = BrowserEngineInteractionState.webKitVersion
    ) -> Data {
        func bytes(_ value: some FixedWidthInteger) -> Data { withUnsafeBytes(of: value.littleEndian) { Data($0) } }
        let build = Data(build.utf8)
        let address = Data(url.absoluteString.utf8)
        var frame = Data("CRTS".utf8) + bytes(format) + bytes(UInt16(build.count)) + bytes(UInt32(address.count))
        if format > 1 { frame += bytes(UInt32(history?.count ?? 0)) }
        frame += build + address
        frame += history ?? Data()
        return frame + state
    }

    private func keep(_ frame: Data, tabID: UUID, profileID: UUID) throws -> URL {
        let profile = directory.appending(path: profileID.uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: profile, withIntermediateDirectories: true)
        let file = profile.appending(path: "\(tabID.uuidString).webarchive-state")
        try frame.write(to: file)
        return file
    }

    private func load(_ url: URL, in webView: WKWebView) async throws {
        webView.loadSimulatedRequest(URLRequest(url: url), responseHTML: "<!doctype html><p>\(url.path)</p>")
        for _ in 0..<200 where webView.url != url || webView.isLoading {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(webView.url, url)
    }
}
