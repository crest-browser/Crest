import Foundation
import Observation

/// The Mac finds the browsers installed here, holds access to their data
/// folders, reads the chosen browser and imports its passwords. The core
/// holds the setup walk and import review.
@Observable
@MainActor
final class BrowserOnboardingFlow {
    // MARK: - Variables

    let browser: BrowserStore
    /// The manual setup the core holds, which the manual-setup step edits.
    let manualSetup: BrowserManualSetupModel

    private(set) var request: BrowserOnboardingRequest
    private(set) var installedSources: [BrowserInstalledImportSource] = []
    /// The browsers setup found by looking, once the person asked it to scan.
    private(set) var unlistedSources: [BrowserInstalledImportSource] = []
    /// Whether the person asked setup to scan the browsers' data. Until then
    /// setup reads only the browser the person chooses, when they go on.
    private(set) var hasScanned = false
    /// The found browser `ImportSource.otherChromium` imports, by its app.
    private var chosenUnlistedSourceURL: URL?
    private var completionTask: Task<Void, Never>?
    var completionFailure: String?

    @ObservationIgnored private let sourceDiscovery: any BrowserInstalledImportSourceDiscovering
    @ObservationIgnored private let dataAccessProvider: any BrowserOnboardingDataAccessProviding
    @ObservationIgnored private let importCommitter: any BrowserOnboardingImportCommitting
    @ObservationIgnored private let importReader: any BrowserOnboardingImportReading
    /// What installs the extensions an import brings, when the engine runs any.
    @ObservationIgnored private let extensionInstaller: (any BrowserImportedExtensionInstalling)?
    /// The data of the browser being read, which its passwords come from.
    @ObservationIgnored private var currentImportPayload: BrowserDetectedImportPayload?
    @ObservationIgnored private var commitTask: Task<Void, Never>?
    @ObservationIgnored private var readTask: Task<Void, Never>?
    @ObservationIgnored private var finalizationTask: Task<Result<BrowserPasswordImportResult, any Error>, Never>?
    @ObservationIgnored private var pendingResetRequest: BrowserOnboardingRequest?
    /// The session the review would leave, or the rule that refused it, until
    /// its choices change.
    @ObservationIgnored private var previewCache:
        (choices: [SetupReviewSpace], outcome: Result<BrowserSessionPreview, Rejection>)?
    /// The browser the manual setup would leave, which the live preview draws.
    @ObservationIgnored let draftPreview = BrowserSetupDraftPreview()
    @ObservationIgnored private var operationGeneration = 0

    /// Setup as the core holds it, or nil before it opens.
    var state: SetupFlowState? { browser.core.state.setupFlow }

    var failure: SetupFailure? { state?.failure }
    var review: SetupImportReview? { state?.review }

    var isReading: Bool { state?.phase == .reading }
    var holdsWalk: Bool { completionTask != nil || state?.phase.holdsWalk == true }
    var isImportSelectionLocked: Bool { completionTask != nil || state?.phase.isBusy == true }

    // MARK: - Initializers

    /// A flow for `request` over `browser`'s workspace. It sends the core
    /// nothing until `start`, since a view may build it more than once.
    init(
        request: BrowserOnboardingRequest,
        browser: BrowserStore,
        sourceDiscovery: any BrowserInstalledImportSourceDiscovering = LiveBrowserInstalledImportSourceDiscovery(),
        dataAccessProvider: any BrowserOnboardingDataAccessProviding = LiveBrowserOnboardingDataAccessProvider(),
        importReader: (any BrowserOnboardingImportReading)? = nil,
        importCommitter: any BrowserOnboardingImportCommitting = LiveBrowserOnboardingImportCommitter(),
        extensionInstaller: (any BrowserImportedExtensionInstalling)? = nil
    ) {
        self.request = request
        self.browser = browser
        self.sourceDiscovery = sourceDiscovery
        self.dataAccessProvider = dataAccessProvider
        self.importCommitter = importCommitter
        self.extensionInstaller = extensionInstaller
        self.importReader = importReader ?? LiveBrowserOnboardingImportReader(core: browser.core)
        manualSetup = BrowserManualSetupModel(core: browser.core)
    }

    // MARK: - Actions - Lifecycle

    /// Opens setup in the core for the request, offering the browsers found.
    func start() {
        send(StartSetup(workspaceID: browser.family.workspaceID, entry: request.entryPoint))
        offerInstalledSources()
    }

    /// Finds the browsers installed on this Mac by their apps, reading none
    /// of their data, and offers them to setup.
    func discoverInstalledSources() {
        installedSources = sourceDiscovery.installedSources()
        offerInstalledSources()
    }

    private func offerInstalledSources() {
        guard state != nil else { return }
        let unlisted: [ImportSource] = unlistedSources.isEmpty ? [] : [.otherChromium]
        send(OfferImportSources(installed: installedSources.map(\.application) + unlisted))
    }

    /// Reads what each listed browser keeps, and looks for the browsers built
    /// on Chromium that setup does not list, offering them beside the listed
    /// ones. macOS may say Crest looked at other apps' data, so setup scans
    /// only when the person asks.
    func scanForMore() {
        guard !isImportSelectionLocked else { return }
        installedSources = installedSources.map(sourceDiscovery.scanned)
        unlistedSources = sourceDiscovery.unlistedSources()
        hasScanned = true
        offerInstalledSources()
    }

    /// Every browser setup offers: the listed ones, then those it found.
    var offeredSources: [BrowserInstalledImportSource] { installedSources + unlistedSources }

    func isSelected(_ source: BrowserInstalledImportSource) -> Bool {
        guard state?.source == source.application else { return false }
        return source.application != .otherChromium || source.applicationURL == chosenUnlistedSourceURL
    }

    func reset(for request: BrowserOnboardingRequest) {
        guard finalizationTask == nil else {
            pendingResetRequest = request
            operationGeneration &+= 1
            return
        }
        applyReset(for: request)
    }

    private func applyReset(for request: BrowserOnboardingRequest) {
        invalidateOperations()
        self.request = request
        chosenUnlistedSourceURL = nil
        currentImportPayload = nil
        previewCache = nil
        start()
    }

    /// Stops what this Mac is doing for setup as the window goes. An import
    /// already applying finishes.
    func cancelOperations() {
        guard finalizationTask == nil else { return }
        invalidateOperations()
        if isReading { send(CancelImportRead()) }
    }

    // MARK: - Actions - Steps

    func show(_ place: SetupPlace) {
        guard !holdsWalk else { return }
        completionFailure = nil
        send(ShowSetupPlace(place: place))
    }

    /// Finishes setup: the core applies the manual setup and completes setup
    /// on this device, and the guide opens where the core names it.
    func completeSetup(
        progress: BrowserOnboardingProgressStore,
        spaceAccess: BrowserSpaceAccessController,
        onCompleted: @escaping @MainActor () -> Void
    ) {
        guard !isImportSelectionLocked else { return }
        let generation = operationGeneration
        let browser = self.browser
        completionFailure = nil
        completionTask = Task { @MainActor [weak self] in
            let result = await BrowserSetupFinish.finish(browser: browser, spaceAccess: spaceAccess)
            guard let self, !Task.isCancelled, operationGeneration == generation else { return }
            completionTask = nil
            result.apply(
                to: BrowserOnboardingSetupFinishing(flow: self, progress: progress, onCompleted: onCompleted))
        }
    }

    // MARK: - Actions - Reading

    /// Reads the chosen browser from a scan, a saved grant or its data
    /// folder, asking for a folder only when those yield nothing.
    func chooseSource(_ source: BrowserInstalledImportSource?) {
        guard !isImportSelectionLocked else { return }
        send(SelectImportSource(source: source?.application, read: true))
        chosenUnlistedSourceURL = source?.application == .otherChromium ? source?.applicationURL : nil
        currentImportPayload = nil
        previewCache = nil
        guard let source, state?.phase == .reading, state?.source == source.application else { return }
        let application = source.application
        if source.hasReadableDetectedData, let payload = source.detectedPayload {
            readImport(payload)
            return
        }
        if let access = dataAccessProvider.resolve(for: application) {
            let data = application.importData(in: access.url)
            if !data.profiles.isEmpty {
                readImport(
                    BrowserDetectedImportPayload(application: application, data: data), activeDirectoryAccess: access)
                return
            }
            access.stopAccessing()
            dataAccessProvider.clear(for: application)
        }
        if source.detectedPayload == nil {
            let scanned = scannedSource(source)
            if scanned.hasReadableDetectedData, let payload = scanned.detectedPayload {
                readImport(payload)
                return
            }
        }
        chooseBrowserDataAccess(for: application)
    }

    /// `source` with its data folder read now, kept among the browsers setup
    /// offers.
    private func scannedSource(_ source: BrowserInstalledImportSource) -> BrowserInstalledImportSource {
        let scanned = sourceDiscovery.scanned(source)
        if let index = installedSources.firstIndex(where: { $0.id == source.id }) {
            installedSources[index] = scanned
        }
        return scanned
    }

    private func chooseBrowserDataAccess(for application: ImportSource) {
        let generation = operationGeneration
        dataAccessProvider.chooseDataFolder(for: application) { [weak self] folderURL in
            guard let self, operationGeneration == generation else { return }
            guard state?.phase == .reading, state?.source == application else { return }
            guard let folderURL else {
                send(CancelImportRead())
                return
            }
            let access = BrowserImportDataDirectoryAccess(url: folderURL)
            let data = application.importData(in: folderURL)
            guard !data.profiles.isEmpty else {
                access.stopAccessing()
                send(FailImport(source: application, reason: .dataFolder, detail: nil))
                return
            }
            try? dataAccessProvider.remember(folderURL, for: application)
            readImport(
                BrowserDetectedImportPayload(application: application, data: data), activeDirectoryAccess: access)
        }
    }

    private func readImport(
        _ payload: BrowserDetectedImportPayload,
        activeDirectoryAccess: BrowserImportDataDirectoryAccess? = nil
    ) {
        let generation = operationGeneration
        readTask = Task { @MainActor [weak self, importReader] in
            defer {
                activeDirectoryAccess?.stopAccessing()
                if self?.operationGeneration == generation { self?.readTask = nil }
            }
            do {
                try Task.checkCancellation()
                let output = try await importReader.read(payload)
                guard let self, operationGeneration == generation, isReading, state?.source == payload.application
                else { return }
                _ = try browser.core.send(
                    ReviewImport(
                        source: payload.application, spaces: output.imported.map(\.seed),
                        passwords: output.passwordCandidates.map(\.routingSource),
                        extensions: extensionInstaller == nil ? [] : output.extensions,
                        leftOut: output.leftOut, title: chosenSource?.title))
                currentImportPayload = payload
            } catch {
                guard let self, operationGeneration == generation, isReading, state?.source == payload.application
                else { return }
                if error is CancellationError {
                    send(CancelImportRead())
                } else {
                    send(FailImport(source: payload.application, reason: .read, detail: error.personFacingDescription))
                }
            }
        }
    }

    // MARK: - Actions - Reviewing

    func incoming(_ id: UUID) -> SetupReviewSpace? {
        review?.spaces.first { $0.source.id == id && $0.included && $0.destinationID == nil }
    }

    /// The session the review would leave, or the rule that refused it. The
    /// core answers once each time the review's choices change, and a review
    /// that brings no Space has nothing to preview.
    func reviewPreview() -> Result<BrowserSessionPreview, Rejection>? {
        guard let review, hasIncomingSpaces else { return nil }
        if let previewCache, previewCache.choices == review.spaces { return previewCache.outcome }
        let outcome: Result<BrowserSessionPreview, Rejection>
        do {
            outcome = .success(try browser.reviewedImportPreview())
        } catch {
            outcome = .failure(error)
            Self.logRefusal(error, of: "preview", review)
        }
        previewCache = (review.spaces, outcome)
        return outcome
    }

    // MARK: - Actions - Importing

    /// Imports the review: the core applies it, and this reads and imports
    /// the passwords it brings. The core refuses a review that brings no Space.
    func commitReviewedImport(onCompleted: @escaping @MainActor () -> Void) {
        guard let review, !isImportSelectionLocked else { return }
        do {
            _ = try browser.core.send(BeginImportCommit())
        } catch {
            send(FailImport(source: review.source, reason: .import, detail: error.explanation))
            return
        }
        let generation = operationGeneration
        let payload = currentImportPayload
        commitTask = Task { @MainActor [weak self] in
            await self?.performImportCommit(
                review: review, payload: payload, generation: generation, onCompleted: onCompleted)
        }
    }

    private func performImportCommit(
        review: SetupImportReview, payload: BrowserDetectedImportPayload?, generation: Int,
        onCompleted: @MainActor () -> Void
    ) async {
        defer { finishImportCommit(generation: generation) }
        do {
            let preparedImport = try await importCommitter.prepare(review: review, payload: payload)
            try Task.checkCancellation()
            guard operationGeneration == generation else { return }

            // Finalization is the point of no return. It runs in its own task so
            // reset and window dismissal cannot leave the session or Keychain
            // credential import only partially applied.
            let importCommitter = self.importCommitter
            let browser = self.browser
            let finalizationTask: Task<Result<BrowserPasswordImportResult, any Error>, Never> = Task { @MainActor in
                do {
                    return .success(
                        try await importCommitter.finalize(
                            review: review, preparedImport: preparedImport, browser: browser))
                } catch {
                    return .failure(error)
                }
            }
            self.finalizationTask = finalizationTask
            let outcome = await finalizationTask.value
            guard !finishImportFinalization(), operationGeneration == generation else { return }
            switch outcome {
            case .success(let passwords):
                currentImportPayload = nil
                if let extensionInstaller, !review.extensionInstalls.isEmpty {
                    extensionInstaller.installImported(review.extensionInstalls)
                }
                send(
                    FinishImportCommit(
                        passwordCount: passwords.importedCount, unsavedPasswordCount: passwords.unsavedCount))
                if state?.phase == .idle { onCompleted() }
            case .failure(let error):
                Self.logRefusal(error, of: "import", review)
                send(FailImport(source: review.source, reason: .import, detail: error.personFacingDescription))
            }
        } catch is CancellationError {
            return
        } catch {
            guard operationGeneration == generation else { return }
            Self.logRefusal(error, of: "import", review)
            send(FailImport(source: review.source, reason: .import, detail: error.personFacingDescription))
        }
    }

    private func finishImportCommit(generation: Int) {
        guard finalizationTask == nil, operationGeneration == generation else { return }
        commitTask = nil
    }

    /// The import finished applying. Answers whether a reset waited for it,
    /// which has now run.
    private func finishImportFinalization() -> Bool {
        finalizationTask = nil
        commitTask = nil
        guard let pendingResetRequest else { return false }
        self.pendingResetRequest = nil
        applyReset(for: pendingResetRequest)
        return true
    }

    // MARK: - Actions - Logging

    /// Writes why `step` of importing `review` failed to Crest's log: the
    /// rule that refused it, and for an import the core couldn't work out, the
    /// exception and methods it names, which hold nothing the browser's data
    /// holds.
    private static func logRefusal(_ error: any Error, of step: String, _ review: SetupImportReview) {
        var message = "Crest couldn’t \(step) the \(review.title) import: \(DiagnosticLog.describe(error))"
        if let refusal = (error as? Rejection)?.unpreparedImport { message += " (\(refusal.cause))" }
        DiagnosticLog.imports.error(message)
    }

    // MARK: - Actions - Sending

    /// Sends `intent` to the core. A refused intent leaves setup as the core
    /// holds it.
    private func send(_ intent: some Intent) {
        _ = try? browser.core.send(intent)
    }

    private func invalidateOperations() {
        operationGeneration &+= 1
        completionTask?.cancel()
        completionTask = nil
        completionFailure = nil
        readTask?.cancel()
        readTask = nil
        commitTask?.cancel()
        commitTask = nil
    }
}
