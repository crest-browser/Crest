import Foundation

/// Keeps pending copies and hands the core's retention decisions to the
/// native archive. Only the platform reads the engine's opaque bytes.
@MainActor
final class BrowserTabStateCoordinator {
    // MARK: - Variables

    private let archive: (any BrowserTabStateArchiving)?
    private var pendingCopies: [TabPageAssignment: BrowserTabStateEnvelope] = [:]
    private var appliedRevision: Int64 = 0

    var copies: [TabPageAssignment] { Array(pendingCopies.keys) }
    var historyRevision: Int64? { archive == nil ? nil : appliedRevision }
    var archivesResidentPages: Bool { archive != nil }

    // MARK: - Initializers

    init(archive: (any BrowserTabStateArchiving)?) {
        self.archive = archive
    }

    // MARK: - Actions - Copies

    func retainCopies(for tabIDs: Set<UUID>) {
        pendingCopies = pendingCopies.filter { tabIDs.contains($0.key.tabID) }
    }

    /// Keeps what the copy `assignment` opens with: its engine state, the
    /// core's history, or both. A page with no engine state yet still has the
    /// history the core keeps for it.
    func prepareCopy(_ state: Data?, url: URL?, history: Data?, for assignment: BrowserTabRuntimeAssignment) {
        guard state != nil || history != nil else { return }
        pendingCopies[assignment] = BrowserTabStateEnvelope(
            interactionState: state ?? Data(), url: url, history: history)
    }

    // MARK: - Actions - Archiving

    func archivePage(_ page: BrowserPlatformPage, for tabID: UUID) {
        archivePage(page, showing: page.live.documentURL, for: tabID)
    }

    /// Archives the page's state as showing `url`, for a page whose live state
    /// the core no longer holds.
    func archivePage(_ page: BrowserPlatformPage, showing url: URL?, for tabID: UUID) {
        // WebKit drives adopted popups; they are never persisted as user tabs.
        guard let archive, !page.wasOpenedAsPopup, let allowed = page.corePage.archivedHistory,
            allowed.file == TabPageAssignment(tabID: tabID, spaceID: page.spaceID, profileID: page.profileID)
        else { return }
        // The core keeps the page's history whether or not its engine has
        // state to keep yet, as before its first document commits. Such a
        // page keeps the engine state its archive already holds, so an empty
        // renderer never replaces a useful one.
        let history = allowed.archive
        var state = page.interactionState
        var shown = url
        if state == nil, history != nil,
            let kept = archive.archivedState(profileID: page.profileID, tabID: tabID)
                .flatMap(BrowserTabStateEnvelope.decode),
            kept.isRestorable
        {
            state = kept.interactionState
            shown = kept.url
        }
        guard state != nil || history != nil else { return }
        archive.archive(
            interactionState: state ?? Data(),
            url: shown,
            history: history,
            profileID: page.profileID,
            tabID: tabID
        )
    }

    /// The pending copy or disk state for this address. The history and
    /// engine state come from one read, even on the first load of a cold tab.
    func envelope(for assignment: BrowserTabRuntimeAssignment, expecting url: URL?) -> BrowserTabStateEnvelope? {
        guard let url else { return nil }
        let pending = pendingCopies[assignment]
        if let pending,
            SamePage.restoresArchivedState(archivedURL: pending.url, tabURL: url)
        {
            return pending
        }
        guard let archive,
            let archived = archive.archivedState(profileID: assignment.profileID, tabID: assignment.tabID),
            let envelope = BrowserTabStateEnvelope.decode(archived),
            envelope.isReadable,
            SamePage.restoresArchivedState(archivedURL: envelope.url, tabURL: url)
        else { return nil }
        return envelope
    }

    /// Only a successfully opened page consumes the pending copy.
    func opened(_ assignment: BrowserTabRuntimeAssignment) {
        pendingCopies.removeValue(forKey: assignment)
    }

    // MARK: - Actions - Retention

    func apply(_ changes: TabPageReconciliation) {
        for copy in changes.discardCopies { pendingCopies.removeValue(forKey: copy) }
        guard let history = changes.history, let archive else { return }
        appliedRevision = history.revision
        archive.pruneStates(
            keeping: Dictionary(uniqueKeysWithValues: history.profiles.map { ($0.profileID, Set($0.tabIDs)) }))
    }

    func discardState(matching assignment: BrowserTabRuntimeAssignment) {
        pendingCopies.removeValue(forKey: assignment)
        removeState(profileID: assignment.profileID, tabID: assignment.tabID)
    }

    func removeState(profileID: UUID, tabID: UUID) {
        archive?.removeState(profileID: profileID, tabID: tabID)
    }

    func removeStates(profileID: UUID) {
        archive?.removeStates(profileID: profileID)
    }

    func flushPendingWrites() async {
        await archive?.flushPendingWrites()
    }
}
