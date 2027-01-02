import AppKit
import SwiftUI
import XCTest

@testable import Crest

@MainActor
final class BrowserOnboardingFlowTests: XCTestCase {
    /// Setup reads no browser's data until the person asks: opening it lists
    /// the browsers by their apps, and going on with one reads that one alone.
    func testSetupReadsOnlyTheBrowserThePersonGoesOnWith() async throws {
        let discovery = RecordingSourceDiscovery(read: [source(.chrome), source(.arc)])
        let flow = makeFlow(
            sourceDiscovery: discovery,
            reader: SequencedImportReader(
                results: [.success(readOutput(application: .chrome, spaces: [makeSpace(name: "Chrome")]))]))
        flow.start()
        flow.discoverInstalledSources()
        XCTAssertEqual(flow.offeredSources.map(\.application), [.chrome, .arc])
        XCTAssertTrue(discovery.readApplications.isEmpty)

        flow.show(.setupStepPlace(SetupStepPlace(step: .bring)))
        var shown: UUID?
        let pages = BrowserSetupPages(
            flow: flow, shownSpaceID: Binding(get: { shown }, set: { shown = $0 }), openSpace: { _ in })
        let page = try XCTUnwrap(pages.session(for: XCTUnwrap(flow.state)))
        page.follow(owner: self) {}
        _ = try page.snapshot()
        func choose(_ source: ImportSource) throws {
            var writer = WireWriter()
            ImportPageSelection(index: 0, application: source).encode(into: &writer)
            _ = try page.respond(to: .choose, data: Data(writer.bytes))
        }
        XCTAssertThrowsError(try choose(.arc))
        XCTAssertTrue(discovery.readApplications.isEmpty)
        try choose(.chrome)
        try await waitUntil { flow.state?.phase == .reviewing }
        XCTAssertEqual(discovery.readApplications, [.chrome])
        try choose(.chrome)
        let review = try XCTUnwrap(pages.session(for: XCTUnwrap(flow.state)))
        review.follow(owner: self) {}
        let data = try review.snapshot()
        XCTAssertNil(data.range(of: Data("https://example.com".utf8)))
        XCTAssertThrowsError(try choose(.chrome))
        var writer = WireWriter()
        let id = try XCTUnwrap(flow.review?.spaces.first?.source.id)
        writer.writeUUID(id)
        _ = try review.respond(to: .open, data: Data(writer.bytes))
        XCTAssertEqual(shown, id)
    }

    /// Looking at setup's copy, which opens a Start Page in each Space it
    /// shows, changes nothing in the browser setup finishes into, and renaming
    /// a folder in it leaves that browser's tabs in their order and splits.
    func testSetupCarriesOnlyWhatThePersonChangedInItsCopy() throws {
        let (folder, split) = (UUID(), UUID())
        func tab(_ title: String, folder: UUID? = nil, split: UUID? = nil) -> TabState.Seed {
            TabState.Seed(
                title: title, url: URL(string: "https://\(title).example"), placement: .current, folderID: folder,
                splitGroupID: split)
        }
        let tabs = [
            tab("first"), tab("filed", folder: folder), tab("left", split: split), tab("right", split: split),
            tab("last"),
        ]
        let space = SpaceState.Seed(
            name: "Changed", folders: [FolderState.Seed(id: folder, title: "Folder", location: .current)], tabs: tabs)
        let other = makeSpace(name: "Other")
        let seed = SessionState.Seed(spaces: [other, space])
        let copy = BrowserStore(seed: seed, showing: other.id)
        copy.showSetupSpace(space.id)
        XCTAssertEqual(copy.spaceModel(space.id)?.tabs.models.count, tabs.count + 1)
        XCTAssertTrue(BrowserSetupCopyEdits(from: seed, to: copy.spaceModels.map(\.value)).isEmpty)

        _ = try copy.core.send(
            RenameFolder(workspaceID: copy.family.workspaceID, spaceID: space.id, folderID: folder, title: "Renamed"))
        let finished = BrowserStore(seed: seed, showing: other.id)
        BrowserSetupCopyEdits(from: seed, to: copy.spaceModels.map(\.value)).replay(into: finished)

        let held = try XCTUnwrap(finished.spaceModel(space.id))
        XCTAssertEqual(held.folders.model(folder)?.title, "Renamed")
        XCTAssertEqual(held.tabs.models.map(\.id), tabs.map(\.id))
        XCTAssertEqual(held.tabs.models.filter { $0.splitGroupID == split }.map(\.id), [tabs[2].id, tabs[3].id])
    }

    private func makeFlow(
        sourceDiscovery: any BrowserInstalledImportSourceDiscovering,
        reader: any BrowserOnboardingImportReading,
        importCommitter: any BrowserOnboardingImportCommitting = LiveBrowserOnboardingImportCommitter(),
        extensionInstaller: (any BrowserImportedExtensionInstalling)? = nil
    ) -> BrowserOnboardingFlow {
        BrowserOnboardingFlow(
            request: BrowserOnboardingRequest(entryPoint: .importBrowser),
            browser: BrowserStore(seed: .preview),
            sourceDiscovery: sourceDiscovery,
            dataAccessProvider: StubDataAccessProvider(),
            importReader: reader,
            importCommitter: importCommitter,
            extensionInstaller: extensionInstaller
        )
    }

    private func source(
        _ application: ImportSource,
        hasDetectedData: Bool = true,
        detectedDataURL: URL? = nil
    ) -> BrowserInstalledImportSource {
        BrowserInstalledImportSource(
            application: application,
            applicationURL: URL(fileURLWithPath: "/Applications/\(application.title).app"),
            detectedPayload: BrowserDetectedImportPayload(
                application: application,
                profiles: [
                    ImportProfile(
                        id: "Default",
                        name: "Default",
                        bookmarksPath: hasDetectedData
                            ? (detectedDataURL ?? URL(fileURLWithPath: #filePath)).path
                            : nil,
                        sessionPath: nil
                    )
                ]
            )
        )
    }

    private func makeSpace(name: String) -> SpaceState.Seed {
        let tab = TabState.Seed(
            title: "Example",
            url: URL(string: "https://example.com"),
            placement: .current
        )
        return SpaceState.Seed(name: name, symbol: "square.and.arrow.down", accent: .indigo, tabs: [tab])
    }

    /// What reading `application` brings: `spaces`, as the core holds them.
    private func readOutput(
        application: ImportSource,
        spaces: [SpaceState.Seed]
    ) -> BrowserOnboardingImportReadOutput {
        BrowserOnboardingImportReadOutput(
            imported: BrowserStore(seed: SessionState.Seed(spaces: spaces)).snapshot.spaces,
            passwordCandidates: []
        )
    }

}

/// Lists the browsers by their apps alone and records each one setup reads.
@MainActor
private final class RecordingSourceDiscovery: BrowserInstalledImportSourceDiscovering {
    private let read: [BrowserInstalledImportSource]
    private(set) var readApplications: [ImportSource] = []

    init(read: [BrowserInstalledImportSource]) {
        self.read = read
    }

    func installedSources() -> [BrowserInstalledImportSource] {
        read.map {
            BrowserInstalledImportSource(application: $0.application, applicationURL: $0.applicationURL)
        }
    }

    func scanned(_ source: BrowserInstalledImportSource) -> BrowserInstalledImportSource {
        readApplications.append(source.application)
        return read.first { $0.id == source.id } ?? source
    }
}

private struct StubDataAccessProvider: BrowserOnboardingDataAccessProviding {
    func resolve(
        for application: ImportSource
    ) -> BrowserImportDataDirectoryAccess? {
        nil
    }

    func clear(for application: ImportSource) {}

    func remember(
        _ directoryURL: URL,
        for application: ImportSource
    ) throws {}

    func chooseDataFolder(
        for application: ImportSource,
        completion: @escaping @MainActor (URL?) -> Void
    ) {
        completion(nil)
    }
}

private actor SequencedImportReader: BrowserOnboardingImportReading {
    private var results: [Result<BrowserOnboardingImportReadOutput, TestFailure>]
    private(set) var readCount = 0

    init(results: [Result<BrowserOnboardingImportReadOutput, TestFailure>]) {
        self.results = results
    }

    func read(
        _ payload: BrowserDetectedImportPayload
    ) async throws -> BrowserOnboardingImportReadOutput {
        readCount += 1
        return try results.removeFirst().get()
    }
}

private enum TestFailure: LocalizedError {
    case read

    var errorDescription: String? { "The browser import could not be read." }
}
