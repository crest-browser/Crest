import Foundation
import FoundationModels
import Observation
import os

// MARK: - Types

/// Tidy ran before its word-vector table was downloaded and loaded, or where
/// Apple's on-device model cannot run.
struct TidyUnavailable: Error {}

/// Tidy on this device: whether the person turned it on and it can run, the
/// word table and the keyphrases it keeps meanwhile, and the topics it finds
/// among a Space's loose open tabs, which the core files into Groups.
///
/// It follows the setting for the life of the app, whatever the windows show.
/// Turning Tidy off stops describing tabs, forgets every keyphrase and deletes
/// the word table. While Apple Intelligence is unavailable Tidy only pauses:
/// describing stops, and the table and the keyphrases stay until the person
/// turns Tidy off. A private window's tabs are never described or tidied.
@MainActor
@Observable
final class TabTidying {
    // MARK: - Static Variables

    static let shared = TabTidying()

    /// Whether this device can run Apple's on-device model now: Apple
    /// Intelligence is on and its model is ready.
    static var isModelAvailable: Bool {
        guard #available(macOS 26, *) else { return false }
        return SystemLanguageModel.default.isAvailable
    }

    // MARK: - Variables

    let wordTable: TidyWordTable
    private let descriptions = TidyTabDescriptions()
    @ObservationIgnored private var preferences: BrowserAppPreferenceStore?

    /// Whether the person turned Tidy on. Turning it off stops a Tidy under
    /// way, forgets every keyphrase and deletes the word table at once, before
    /// the setting is written, so no later change can hide it.
    var isOn: Bool {
        get { (preferences ?? .shared).offersTabTidying }
        set {
            if !newValue { stopAll() }
            (preferences ?? .shared).offersTabTidying = newValue
        }
    }

    /// Whether Tidy is on, the on-device model can run, and the word table is
    /// loaded.
    var isReady: Bool { isOn && Self.isModelAvailable && wordTable.embedder != nil }

    /// The Tidy under way in each Space, which turning Tidy off cancels.
    private var runs: [UUID: Task<Void, Never>] = [:]

    /// Counts the changes to the app preferences that hold Tidy's setting and
    /// to Apple Intelligence's availability, each counted the moment it
    /// happens, so a Tidy that began before Tidy was turned off files nothing
    /// after, even once Tidy is on again.
    private nonisolated let settingChanges = OSAllocatedUnfairLock(initialState: 0)

    /// The count of `settingChanges`, which a Tidy compares when it ends.
    var generation: Int { settingChanges.withLock { $0 } }

    /// The Spaces whose last Tidy failed, each with a mark for that run, for a
    /// few seconds after.
    private var failures: [UUID: UUID] = [:]

    // MARK: - Initializers

    init(wordTable: TidyWordTable = TidyWordTable()) {
        self.wordTable = wordTable
    }

    // MARK: - Actions - Following the setting

    /// Keeps the word table and the keyphrases in step with `preferences` and
    /// with Apple Intelligence from now on. Called once, at launch.
    func follow(_ preferences: BrowserAppPreferenceStore) {
        guard self.preferences == nil else { return }
        self.preferences = preferences
        keepInStep()
    }

    /// Applies the setting and the model's availability now, and again
    /// whenever either changes.
    private func keepInStep() {
        let (isOn, canRun) = withObservationTracking {
            (self.isOn, Self.isModelAvailable)
        } onChange: { [weak self, settingChanges = self.settingChanges] in
            // Counted now, not when the task runs, so turning Tidy off and on
            // again before then still stops a Tidy under way.
            settingChanges.withLock { $0 += 1 }
            Task { @MainActor [weak self] in self?.keepInStep() }
        }
        if !isOn {
            stopAll()
        } else if canRun {
            wordTable.load()
        } else {
            descriptions.stopDescribing()
        }
    }

    /// Stops every Tidy under way, so none files anything after, forgets
    /// every keyphrase and deletes the word table, as Tidy turned off does.
    private func stopAll() {
        settingChanges.withLock { $0 += 1 }
        for run in runs.values { run.cancel() }
        descriptions.forgetAll()
        wordTable.remove()
    }

    // MARK: - Actions - Candidates

    /// Observe membership and order apart from titles, so a title change
    /// redraws the background work alone. The core decides which tabs to use.
    static func selection(in space: SpaceModel, of browser: BrowserStore) -> TidySelection? {
        guard browser.spaceModel(space.id) === space else { return nil }
        for tab in space.tabs.models { _ = tab.isLooseWebPage }
        return try? browser.core.query(
            TidyCandidates(workspaceID: browser.family.workspaceID, spaceID: space.id, profileID: space.profileID))
    }

    /// Reads titles and addresses only for the tabs the core has offered to
    /// the model, in the order to describe or sort them.
    static func candidates(
        in space: SpaceModel, of browser: BrowserStore, forSorting: Bool = false
    ) -> [TidyTabCandidate] {
        guard let selection = selection(in: space, of: browser) else { return [] }
        let count = forSorting ? selection.tidiedCount : selection.tabIDs.count
        return selection.tabIDs.prefix(count).compactMap { id in
            guard let tab = space.tabs.model(id), let url = tab.url else { return nil }
            return TidyTabCandidate(TidyPage(tabID: id, title: tab.title, address: url))
        }
    }

    // MARK: - Actions - Describing

    /// Has the model describe `candidates`, the loose tabs of the Space
    /// `spaceID`, in the background while Tidy is on and can run and the
    /// Space holds enough of them, ahead of other Spaces' tabs. Fewer, or
    /// none, withdraw the Space's earlier request. `mayDescribe` is asked
    /// before each tab, so none is described once the Space locks.
    func describe(
        _ candidates: [TidyTabCandidate], in spaceID: UUID, while mayDescribe: @escaping @MainActor () -> Bool
    ) {
        let wanted = isOn && Self.isModelAvailable
        descriptions.describe(wanted ? candidates : [], in: spaceID, while: mayDescribe)
    }

    /// Forgets every keyphrase, which describe what the person browsed, as
    /// when history is cleared.
    func forgetDescriptions() {
        descriptions.forgetAll()
    }

    /// Loads the model ahead of a likely Tidy.
    func prewarm() {
        guard #available(macOS 26, *), isReady else { return }
        TidyTopicFinder.prewarm()
    }

    // MARK: - Actions - Tidying

    /// Whether a Tidy is under way in the Space `spaceID`.
    func isTidying(in spaceID: UUID) -> Bool {
        runs[spaceID] != nil
    }

    /// Whether the last Tidy in the Space `spaceID` failed in the last few
    /// seconds, which the Tidy control says.
    func hasFailed(in spaceID: UUID) -> Bool {
        failures[spaceID] != nil
    }

    /// Runs `tidy` for the Space `spaceID` unless a Tidy is already under way
    /// there, and marks the Space failed for a few seconds when it throws. A
    /// run cancelled because Tidy was turned off ends without failing.
    func run(in spaceID: UUID, _ tidy: @escaping @MainActor () async throws -> Void) {
        guard runs[spaceID] == nil else { return }
        failures[spaceID] = nil
        runs[spaceID] = Task {
            var failed = false
            do {
                try await tidy()
            } catch {
                failed = !Task.isCancelled
                if failed {
                    DiagnosticLog.tidy.error("Tidy couldn't sort tabs: \(TidyTabDescriptions.loggedName(of: error))")
                }
            }
            runs[spaceID] = nil
            guard failed else { return }
            let failure = UUID()
            failures[spaceID] = failure
            try? await Task.sleep(for: .seconds(4))
            // A later run's failure keeps its own few seconds.
            if failures[spaceID] == failure { failures[spaceID] = nil }
        }
    }

    /// The topics among `candidates`, each holding two or more in sidebar
    /// order, with background descriptions paused meanwhile. Throws
    /// `TidyUnavailable` while Tidy isn't ready, or the model's error when
    /// naming fails.
    func topics(for candidates: [TidyTabCandidate]) async throws -> [TidyTopic] {
        guard #available(macOS 26, *), isReady, let embedder = wordTable.embedder else { throw TidyUnavailable() }
        let written = candidates.compactMap { candidate in
            descriptions.keyphrases(for: candidate).map { (candidate.modelDescription, $0) }
        }
        let finder = TidyTopicFinder(
            embedder: embedder, keyphrases: Dictionary(written, uniquingKeysWith: { first, _ in first }))
        return try await descriptions.pausing { try await finder.topics(for: candidates) }
    }
}
