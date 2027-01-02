import CloudKit
import Foundation

/// Carries records between the core and iCloud through CloudKit's sync engine,
/// as every sync engine does for the core: it makes the moves of an exchange the
/// core decides, asks the core which records go next, and tells it what the
/// cloud sent, saved or refused. It decides none of it, and never reads the
/// journal itself. What changed reaches the app through the core's wake, never
/// through the answers here. The core also keeps the engine's own state in its
/// device store: the saved cursor, each record's server fields, and when a full
/// pull, an account decision or this device's overwrite holds; `transport` is
/// what it last answered. Every call into the core runs off the main thread.
///
/// CloudKit's engine also sends and fetches by itself when the system finds it
/// a good moment, and asks the same questions then.
actor BrowserCloudSyncEngine {
    // MARK: - Static Variables

    /// The most records one batch asks the core for, which is the most CloudKit
    /// takes in a request.
    private static let batchSize = 250

    // MARK: - Variables

    private let database: @Sendable () -> CKDatabase
    private let core: CrestCore
    private let codec: BrowserCloudRecordCodec
    private let report: @Sendable (BrowserCloudTransportNews) async -> Void
    private var transport: CloudTransportState
    private var engine: CKSyncEngine?
    private var eventFailureDescription: String?
    private var isLoadingEverything = false
    private var isStopped = false

    init(
        configuration: BrowserCloudSyncConfiguration,
        core: CrestCore,
        report: @escaping @Sendable (BrowserCloudTransportNews) async -> Void
    ) throws {
        self.codec = BrowserCloudRecordCodec(zoneName: configuration.zoneName)
        self.database = {
            CKContainer(identifier: configuration.containerIdentifier).privateCloudDatabase
        }
        self.core = core
        self.report = report
        transport = try core.query(CloudTransport())
    }

    func start() async {
        isStopped = false
        guard !transport.awaitsAccountDecision else {
            await report(.pausedForAccountConfirmation)
            return
        }
        let syncEngine = initializedEngine()
        if transport.engineState == nil {
            syncEngine.state.add(pendingDatabaseChanges: [
                .saveZone(codec.recordZone)
            ])
        }
        // The engine fetches on a push, and one sent while Crest was closed
        // never arrives; it sends when a save is first queued, and saves
        // queued while a full pull held them back are not new. A start
        // fetches and sends once, as Sync Now does, and the status says how
        // that went.
        _ = try? await exchange(everything: false)
    }

    func stop() async {
        isStopped = true
        await engine?.cancelOperations()
        engine = nil
    }

    func notifyLocalChanges() async {
        guard !isStopped, !transport.awaitsAccountDecision else { return }
        let syncEngine = initializedEngine()
        await enqueueLocalChanges(on: syncEngine)
    }

    func syncNow() async throws {
        guard !isStopped else { throw CancellationError() }
        guard !transport.awaitsAccountDecision else {
            await report(.pausedForAccountConfirmation)
            return
        }
        _ = try await exchange(everything: false)
    }

    /// Downloads every record in Crest's zone and merges it, then exchanges
    /// what else changed. Answers how many records the zone held.
    func pullFromICloud() async throws -> Int {
        guard !isStopped, !transport.awaitsAccountDecision, !isLoadingEverything else {
            throw BrowserCloudSyncError.remoteChangeNotApplied(String(localized: "Sync is paused."))
        }
        return try await exchange(everything: true)
    }

    // MARK: - Actions - Exchanges

    /// Makes the moves the core decides until it says the exchange is over.
    /// Reports syncing, then idle or the failure it throws. Answers how many
    /// records a full download held, or none without one.
    private func exchange(everything: Bool) async throws -> Int {
        eventFailureDescription = nil
        await report(.syncing)
        do {
            var downloaded = 0
            var move = try await decide(BeginSyncExchange(everything: everything))
            while true {
                switch move.kind {
                case .download:
                    try await initializedEngine().fetchChanges(.init(scope: .zoneIDs([codec.recordZoneID])))
                case .downloadEverything:
                    downloaded = try await downloadEverything()
                case .upload:
                    let syncEngine = initializedEngine()
                    await enqueueLocalChanges(on: syncEngine)
                    try await syncEngine.sendChanges(.init(scope: .zoneIDs([codec.recordZoneID])))
                case .pause:
                    await report(.pausedForAccountConfirmation)
                    return downloaded
                case .finish:
                    await report(.idle)
                    return downloaded
                }
                guard !isStopped else { throw CancellationError() }
                // `fetchChanges` and `sendChanges` return normally even when the
                // events they drove failed, so reporting success from here would
                // paint "Up to date" over records that never landed.
                if let failure = eventFailureDescription {
                    throw BrowserCloudSyncError.remoteChangeNotApplied(failure)
                }
                move = try await decide(ContinueSyncExchange())
            }
        } catch {
            _ = try? await ask(EndSyncExchange())
            await report(.failed(Self.describe(error)))
            throw error
        }
    }

    /// The move the core answers `intent` with.
    private func decide(_ intent: some SyncEngineIntent) async throws -> SyncMove {
        let receipts = try await ask(intent)
        await reportTaken(receipts)
        guard let move = receipts.move else { preconditionFailure("The core decided no move.") }
        return move
    }

    /// Hands the core every record the zone holds. Answers how many it held.
    private func downloadEverything() async throws -> Int {
        isLoadingEverything = true
        defer { isLoadingEverything = false }
        let snapshot = try await BrowserCloudSnapshotLoader(database: database(), codec: codec).load()
        // An incomplete snapshot must never decide what this device holds;
        // the core refuses one whose payloads it cannot all read.
        guard snapshot.unreadable == 0 else {
            throw BrowserCloudSyncError.remoteChangeNotApplied(
                String(
                    localized: "Some iCloud records could not be read. Update Crest on all devices and try again."))
        }
        guard !isStopped, !transport.awaitsAccountDecision else {
            throw BrowserCloudSyncError.remoteChangeNotApplied(
                String(localized: "The iCloud account changed during the download."))
        }
        await reportTaken(try await ask(TakeWholeCloud(records: snapshot.records)))
        return snapshot.records.count
    }

    /// Hands the core records that arrived with their server fields. It holds
    /// both, and any engine state saved after them, until it has the session
    /// take them together, so a long download does not rebuild the session for
    /// each small batch. Reports the ones it took, now or from earlier batches,
    /// and answers those it left out.
    @discardableResult
    private func takeArrivals(
        _ records: [SyncRecord], _ fields: CloudFieldChanges
    ) async throws -> [SyncRecordReference] {
        try await reportTaken(ask(TakeCloudArrivals(records: records, fields: Array(fields.updated.values))))
    }

    /// Has the core take whatever waits. Answers the records it left out.
    @discardableResult
    private func settleArrivals() async throws -> [SyncRecordReference] {
        try await reportTaken(ask(SettleCloudArrivals()))
    }

    /// Reports what the session took and left out, and answers the records it
    /// left out.
    @discardableResult
    private func reportTaken(_ receipts: CloudTransportReceipts) async -> [SyncRecordReference] {
        if let taken = receipts.taken, taken > 0, !transport.requiresFullPull { await report(.fetched(taken)) }
        if let skipped = receipts.skipped {
            // A newer build of Crest wrote some of these; the signal tells the
            // person why one device is missing something the others have.
            await report(
                .skippedRecords(
                    skipped.unreadable + skipped.fromNewerBuild, requiresAppUpdate: skipped.fromNewerBuild > 0))
        }
        return receipts.skipped?.records ?? []
    }

    func process(
        _ event: CKSyncEngine.Event,
        syncEngine: CKSyncEngine
    ) async {
        guard !isStopped else { return }
        do {
            switch event {
            case .stateUpdate(let event):
                try await send(SaveCloudEngineState(serialization: JSONEncoder().encode(event.stateSerialization)))
            case .accountChange(let event):
                if try await handleAccountChange(event) {
                    await report(.accountChanged)
                }
            case .fetchedRecordZoneChanges(let event):
                try await handleFetchedRecordZoneChanges(event, syncEngine: syncEngine)
            case .fetchedDatabaseChanges(let event):
                try await handleFetchedDatabaseChanges(event, syncEngine: syncEngine)
            case .sentRecordZoneChanges(let event):
                try await handleSentRecordZoneChanges(event, syncEngine: syncEngine)
            case .didFetchChanges:
                try await settleArrivals()
                await enqueueLocalChanges(on: syncEngine)
            case .willFetchChanges,
                .willFetchRecordZoneChanges,
                .didFetchRecordZoneChanges,
                .willSendChanges,
                .didSendChanges,
                .sentDatabaseChanges:
                break
            @unknown default:
                break
            }
        } catch {
            eventFailureDescription = Self.describe(error)
            await report(.failed(Self.describe(error)))
        }
    }

    func nextFetchChangesOptions(
        _ context: CKSyncEngine.FetchChangesContext,
        syncEngine: CKSyncEngine
    ) async -> CKSyncEngine.FetchChangesOptions {
        var options = context.options
        options.scope = .zoneIDs(context.options.scope.contains(codec.recordZoneID) ? [codec.recordZoneID] : [])
        return options
    }

    /// The next records to send, as the core offers them. The batch takes as many
    /// of them, in the core's order, as CloudKit allows in one request, and the
    /// core offers the others again.
    func makeRecordZoneChangeBatch(
        _ context: CKSyncEngine.SendChangesContext,
        syncEngine: CKSyncEngine
    ) async -> CKSyncEngine.RecordZoneChangeBatch? {
        guard !isStopped, !isLoadingEverything else { return nil }
        // A core that refuses to answer uploads nothing.
        guard let receipts = try? await ask(OfferUploads(most: Self.batchSize)) else { return nil }
        await reportTaken(receipts)
        guard !isStopped, !transport.awaitsAccountDecision, let offered = receipts.offered else { return nil }
        guard !offered.isEmpty else {
            await forgetSettledSaves(on: syncEngine)
            return nil
        }
        let uploads = Dictionary(
            offered.map { (codec.recordID(of: $0.record), $0) }, uniquingKeysWith: { first, _ in first })
        let saves = offered.map { CKSyncEngine.PendingRecordZoneChange.saveRecord(codec.recordID(of: $0.record)) }
            .filter { context.options.scope.contains($0) }
        // The engine takes only saves it knows are waiting.
        syncEngine.state.add(pendingRecordZoneChanges: saves)
        let batchCodec = codec
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: saves) { recordID in
            guard let upload = uploads[recordID] else { return nil }
            return try? batchCodec.record(for: upload.record, reusing: upload.over?.record(for: recordID))
        }
    }

    /// Drops the queued saves of records the journal no longer waits to upload,
    /// such as one another device's newer copy replaced.
    private func forgetSettledSaves(on syncEngine: CKSyncEngine) async {
        guard let waiting = try? await pendingUploads() else { return }
        let kept = Set(waiting.map(codec.recordID(for:)))
        let settled = syncEngine.state.pendingRecordZoneChanges.filter {
            guard case .saveRecord(let id) = $0 else { return false }
            return id.zoneID == codec.recordZoneID && !kept.contains(id)
        }
        syncEngine.state.remove(pendingRecordZoneChanges: settled)
    }

    private func initializedEngine() -> CKSyncEngine {
        if let engine { return engine }
        let configuration = CKSyncEngine.Configuration(
            database: database(),
            // A saved state this build cannot read fetches everything again.
            stateSerialization: transport.engineState.flatMap {
                try? JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: $0)
            },
            delegate: self
        )
        let result = CKSyncEngine(configuration)
        engine = result
        return result
    }

    private func enqueueLocalChanges(on syncEngine: CKSyncEngine) async {
        // A core that refuses to answer queues nothing; the next journal change
        // asks again.
        guard let pending = try? await pendingUploads() else { return }
        guard !isStopped, !transport.awaitsAccountDecision else { return }
        syncEngine.state.add(pendingRecordZoneChanges: pending.map { .saveRecord(codec.recordID(for: $0)) })
    }

    /// The records the core's journal holds waiting to upload, once every
    /// stage the core queued has settled.
    private func pendingUploads() async throws -> [SyncRecordReference] {
        await core.settleSync()
        return try core.query(PendingUploads()).records
    }

    /// Sends the core an intent about the transport's own state on a utility
    /// thread, and keeps the state it answered.
    @discardableResult
    private func send(_ intent: some CloudTransportIntent) async throws -> CloudTransportState {
        _ = try await ask(intent)
        return transport
    }

    /// Sends the core `intent` on a utility thread: the core computes it on the
    /// thread that sends it, never the main thread. Keeps the state it answered,
    /// and answers what else it told.
    private func ask(_ intent: some CloudTransportIntent) async throws -> CloudTransportReceipts {
        let core = core
        return keep(try await Task.detached(priority: .utility) { try core.transport(intent) }.value)
    }

    private func ask(_ intent: some SyncEngineIntent) async throws -> CloudTransportReceipts {
        let core = core
        return keep(try await Task.detached(priority: .utility) { try core.exchange(intent) }.value)
    }

    private func keep(_ changes: [Change]) -> CloudTransportReceipts {
        let receipts = CloudTransportReceipts(changes)
        if let state = receipts.transport { transport = state }
        return receipts
    }

    /// Keeps the server fields `changes` collected, in the core's device store.
    private func record(_ changes: inout CloudFieldChanges) async throws {
        guard !changes.isEmpty else { return }
        try await send(RecordCloudFields(updated: Array(changes.updated.values), removed: Array(changes.removed)))
        changes = CloudFieldChanges()
    }

    /// What the person is told of a failure: a refusal in the core's own words,
    /// anything else as it describes itself.
    private static func describe(_ error: any Error) -> String {
        (error as? Rejection)?.explanation ?? error.localizedDescription
    }

    private func handleFetchedRecordZoneChanges(
        _ event: CKSyncEngine.Event.FetchedRecordZoneChanges,
        syncEngine: CKSyncEngine
    ) async throws {
        guard !transport.awaitsAccountDecision else { return }
        // Each record is read on its own, so one this build cannot read never
        // costs the batch it arrived in: the change token advances whether or
        // not the records were applied, so a batch abandoned that way would
        // never be offered again.
        var records: [SyncRecord] = []
        var unreadable = 0
        var fields = CloudFieldChanges()
        for modification in event.modifications {
            guard modification.record.recordID.zoneID == codec.recordZoneID else { continue }
            fields.update(with: modification.record)
            if let record = codec.syncRecord(from: modification.record) {
                records.append(record)
            } else {
                unreadable += 1
            }
        }
        if !fields.isEmpty { try await takeArrivals(records, fields) }
        if unreadable > 0 { await report(.skippedRecords(unreadable, requiresAppUpdate: false)) }

        // A record somebody deleted from iCloud is saved again; a later batch
        // drops the save of one the journal no longer holds.
        var forgotten = CloudFieldChanges()
        for deletion in event.deletions where deletion.recordID.zoneID == codec.recordZoneID {
            forgotten.remove(recordName: deletion.recordID.recordName)
            if codec.reference(for: deletion.recordID) != nil {
                syncEngine.state.add(pendingRecordZoneChanges: [.saveRecord(deletion.recordID)])
            }
        }
        try await record(&forgotten)
    }

    private func handleFetchedDatabaseChanges(
        _ event: CKSyncEngine.Event.FetchedDatabaseChanges,
        syncEngine: CKSyncEngine
    ) async throws {
        guard !transport.awaitsAccountDecision else { return }
        guard
            let deletion = event.deletions.first(where: {
                $0.zoneID == codec.recordZoneID
            })
        else { return }
        let loss = Self.loss(afterZoneDeletion: deletion.reason)
        try await settleArrivals()
        try await send(ForgetCloudZone(loss: loss))
        if loss.restoresLocalRecords {
            syncEngine.state.add(pendingDatabaseChanges: [
                .saveZone(codec.recordZone)
            ])
            await enqueueLocalChanges(on: syncEngine)
        } else {
            // Somebody removed Crest's data from iCloud on purpose. Recreating
            // the zone and re-uploading every local record would undo that
            // before they finished reading the confirmation sheet. Local Spaces
            // stay untouched; the next deliberate start decides what to upload.
            await report(.cloudDataRemoved)
        }
    }

    /// Why a zone stopped existing, as the core decides whether to rebuild it
    /// from local records. A reason this build cannot name reads as a
    /// deletion, which Crest does not overrule.
    static func loss(afterZoneDeletion reason: CKDatabase.DatabaseChange.Deletion.Reason) -> CloudZoneLoss {
        switch reason {
        case .encryptedDataReset: .encryptedDataReset
        case .purged: .purged
        case .deleted: .deleted
        @unknown default: .deleted
        }
    }

    /// Tells the core what iCloud did with the records it was sent, and queues
    /// again the ones that still wait.
    private func handleSentRecordZoneChanges(
        _ event: CKSyncEngine.Event.SentRecordZoneChanges,
        syncEngine: CKSyncEngine
    ) async throws {
        var saved: [SavedUpload] = []
        for record in event.savedRecords where record.recordID.zoneID == codec.recordZoneID {
            guard let uploaded = codec.uploadedRecord(record) else { continue }
            saved.append(SavedUpload(record: uploaded, fields: CloudRecordFields(record: record)))
        }
        var newer: [NewerCloudCopy] = []
        var missing: [SyncRecordReference] = []
        var refused: [SyncRecordReference] = []
        for failure in event.failedRecordSaves {
            guard let reference = codec.reference(for: failure.record.recordID) else { continue }
            switch failure.error.code {
            case .serverRecordChanged:
                guard let serverRecord = failure.error.serverRecord else { continue }
                newer.append(
                    NewerCloudCopy(
                        reference: reference, record: codec.syncRecord(from: serverRecord),
                        fields: CloudRecordFields(record: serverRecord)))
            case .zoneNotFound:
                missing.append(reference)
                syncEngine.state.add(pendingDatabaseChanges: [.saveZone(codec.recordZone)])
            case .unknownItem:
                missing.append(reference)
            case .batchRequestFailed,
                .networkFailure,
                .networkUnavailable,
                .zoneBusy,
                .serviceUnavailable,
                .notAuthenticated,
                .operationCancelled:
                // Another record failed the request, or the engine tries again.
                break
            default:
                refused.append(reference)
            }
        }
        guard !saved.isEmpty || !newer.isEmpty || !missing.isEmpty || !refused.isEmpty else { return }
        let overwrites = transport.overwritesCloud
        let receipts = try await ask(
            SettleUploads(saved: saved, newer: newer, missing: missing, refused: refused))
        if !saved.isEmpty, !transport.requiresFullPull { await report(.uploaded(saved.count)) }
        var leftOut = await reportTaken(receipts)
        if !overwrites {
            let unreadable = newer.filter { $0.record == nil }.map(\.reference)
            if !unreadable.isEmpty { await report(.skippedRecords(unreadable.count, requiresAppUpdate: false)) }
            leftOut += unreadable
        }
        await enqueueLocalChanges(on: syncEngine)
        // The core offers no save over a server copy this build cannot read, so
        // the engine has nothing to come back for.
        syncEngine.state.remove(
            pendingRecordZoneChanges: leftOut.map { .saveRecord(codec.recordID(for: $0)) })
    }

    /// Whether the account change pauses sync until the person decides which
    /// copy to keep, as the core decides.
    private func handleAccountChange(
        _ event: CKSyncEngine.Event.AccountChange
    ) async throws -> Bool {
        let transition: CloudAccountTransition =
            switch event.changeType {
            case .switchAccounts: .switchAccounts
            case .signOut: .signOut
            case .signIn: .signIn
            @unknown default: .unknown
            }
        return try await send(ObserveCloudAccountChange(transition: transition)).awaitsAccountDecision
    }
}

/// The server fields a CloudKit event changed, collected to keep in one
/// intent: each record's newest, and the records whose fields went.
struct CloudFieldChanges {
    // MARK: - Variables

    private(set) var updated: [String: CloudRecordFields] = [:]
    private(set) var removed: Set<String> = []

    var isEmpty: Bool { updated.isEmpty && removed.isEmpty }

    // MARK: - Actions - Changes

    mutating func update(with record: CKRecord) {
        let fields = CloudRecordFields(record: record)
        removed.remove(fields.recordName)
        updated[fields.recordName] = fields
    }

    mutating func remove(recordName: String) {
        updated.removeValue(forKey: recordName)
        removed.insert(recordName)
    }
}
