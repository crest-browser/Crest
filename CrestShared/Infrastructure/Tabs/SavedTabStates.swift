import CryptoKit
import Foundation

/// The back and forward histories Crest kept on disk itself, in a file per
/// tab, before the core kept them. A launch hands them to the core once, and
/// then they go.
struct SavedTabStates {
    // MARK: - Static Variables

    private static let fileExtension = "webarchive-state"

    // MARK: - Variables

    /// Holds a directory per profile.
    let directory: URL

    // MARK: - Initializers

    init(directory: URL) {
        self.directory = directory
    }

    /// What earlier launches like `environment` kept, or nil for one that
    /// keeps nothing.
    init?(for environment: BrowserLaunchEnvironment) {
        guard
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { return nil }
        let base = support.appending(path: ProductIdentity.storageDirectoryName, directoryHint: .isDirectory)
            .appending(path: "TabState", directoryHint: .isDirectory)
        guard environment.requiresIsolation else {
            directory = base
            return
        }
        guard !environment.isXCTestRuntime, !environment.isSwiftUIPreviewRuntime,
            let identity = environment.persistentIsolationID
        else { return nil }
        let namespace = SHA256.hash(data: Data(identity.utf8)).map { String(format: "%02x", $0) }.joined()
        directory = base.appending(path: "Isolated", directoryHint: .isDirectory)
            .appending(path: namespace, directoryHint: .isDirectory)
    }

    // MARK: - Actions - Handing over

    /// Gives the core what the files keep for the tabs of `browser`'s Spaces,
    /// open and archived, before a window opens a page of theirs, and removes
    /// the files once the core has it all on disk. Until then the next launch
    /// hands them over again, which changes no history the core has.
    @MainActor
    @discardableResult
    func handOver(to browser: BrowserStore) -> Task<Void, Never>? {
        let profiles = profileDirectories
        guard !profiles.isEmpty else { return nil }
        var isHandedOver = true
        for space in browser.spaceModels {
            for tabID in space.tabIDs {
                guard let state = state(of: tabID, profileID: space.profileID), let url = state.url else { continue }
                let kept = state.engineState
                let taking = TakeOverTabHistory(
                    workspaceID: browser.window.workspaceID, spaceID: space.id, tabID: tabID,
                    url: url.absoluteString, archive: state.history, engine: kept?.engine, state: kept?.state)
                if (try? browser.core.send(taking)) == nil { isHandedOver = false }
            }
        }
        guard isHandedOver else { return nil }
        return Task.detached(priority: .utility) { [core = browser.core] in
            guard await core.finishTabHistories() else { return }
            for profile in profiles { try? FileManager.default.removeItem(at: profile) }
        }
    }

    private func state(of tabID: UUID, profileID: UUID) -> SavedTabState? {
        let file = directory.appending(path: profileID.uuidString, directoryHint: .isDirectory)
            .appending(path: tabID.uuidString).appendingPathExtension(Self.fileExtension)
        return (try? Data(contentsOf: file)).flatMap(SavedTabState.init)
    }

    /// The directories of the profiles alone, beside which isolated launches
    /// keep their own.
    private var profileDirectories: [URL] {
        let contents = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        return (contents ?? []).filter { UUID(uuidString: $0.lastPathComponent) != nil }
    }
}
