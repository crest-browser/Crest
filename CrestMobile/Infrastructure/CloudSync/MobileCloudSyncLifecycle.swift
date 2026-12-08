import SwiftUI

/// Syncs iCloud around the app's trips to the background. iOS suspends the
/// app soon after it leaves the screen, and the transport's own schedule stops
/// with it: an edit made just before would wait on this device, and what other
/// devices sent meanwhile would wait for the next edit or for the person to
/// ask. So a window going to the background sends what is left to upload, and
/// the app syncs once it has stayed back a few seconds, at most once a minute,
/// so moving back and forth between apps never queues sync after sync. A merge
/// holds the core while it saves, so one that started the moment the app came
/// back would hold up what the person does first, such as a search.
@MainActor
final class MobileCloudSyncLifecycle {
    // MARK: - Static Variables

    /// The least time between two syncs on return.
    static let returnInterval: Duration = .seconds(60)

    /// How long the app stays active after coming back before it syncs.
    static let returnDelay: Duration = .seconds(8)

    /// How long a window going to the background waits for this device's
    /// edits to reach iCloud, well inside the time iOS grants a background
    /// task.
    static let sendLimit: Duration = .seconds(10)

    // MARK: - Variables

    private let cloudSync: BrowserCloudSyncController
    private let core: CrestCore
    private let clock = ContinuousClock()
    /// Whether every window went to the background since the app was last
    /// active.
    private var wentToBackground = false
    private var lastReturnSync: ContinuousClock.Instant?
    /// The sync on return waiting for `returnDelay` to pass.
    private var returnSync: Task<Void, Never>?

    // MARK: - Initializers

    init(cloudSync: BrowserCloudSyncController, core: CrestCore) {
        self.cloudSync = cloudSync
        self.core = core
    }

    // MARK: - Actions - Lifecycle

    /// Follows the app's phase, which is its most active window's: the app is
    /// in the background only once all its windows are, and back as soon as
    /// one of them is active again.
    func appPhaseDidChange(to phase: ScenePhase) {
        switch phase {
        case .background:
            wentToBackground = true
            returnSync?.cancel()
            returnSync = nil
        case .active:
            guard wentToBackground else { return }
            wentToBackground = false
            syncOnReturn()
        default:
            break
        }
    }

    /// Syncs, sending the edits this device has yet to upload, before iOS
    /// suspends the app. A window going to the background calls it once its
    /// edits are saved and staged, inside the background task that keeps the
    /// app running, and it returns once the sync finishes or `sendLimit`
    /// passes. A sync the limit cuts short goes on while the app runs, and the
    /// next one finishes what it left.
    func sendPendingChanges() async {
        guard let pending = try? core.query(PendingUploads()), !pending.records.isEmpty else { return }
        let (finished, finish) = AsyncStream.makeStream(of: Void.self)
        let deadline = Task {
            do { try await Task.sleep(for: Self.sendLimit) } catch { return }
            finish.finish()
        }
        Task {
            await cloudSync.syncNow()
            finish.finish()
        }
        for await _ in finished {}
        deadline.cancel()
    }

    /// Fetches what other devices sent and sends this device's edits once the
    /// app has stayed active for `returnDelay`, unless a return synced less
    /// than `returnInterval` ago. Going to the background again first drops
    /// it. The core decides the rest: nothing happens while sync is off or
    /// already running, and sync starts again if it had stopped.
    private func syncOnReturn() {
        if let lastReturnSync, lastReturnSync.duration(to: clock.now) < Self.returnInterval { return }
        returnSync?.cancel()
        returnSync = Task { [weak self] in
            do { try await Task.sleep(for: Self.returnDelay) } catch { return }
            guard let self, !Task.isCancelled else { return }
            returnSync = nil
            lastReturnSync = clock.now
            await cloudSync.syncNow()
        }
    }
}
