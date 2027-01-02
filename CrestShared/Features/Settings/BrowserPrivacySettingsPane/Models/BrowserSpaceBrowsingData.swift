import Foundation

/// The sites and clearing actions of the Space and profile that opened the form.
@MainActor
@Observable
final class BrowserSpaceBrowsingData {
    // MARK: - Variables

    private let browser: BrowserStore
    private let workspaceID: UUID
    @ObservationIgnored private var latestRead: UUID?
    let assignment: BrowserSpaceRuntimeAssignment
    var core: CrestCore { browser.core }
    private var isCurrent: Bool {
        guard browser.profileSettingsBrowser.family.workspaceID == workspaceID,
            let space = browser.spaceModel(matching: assignment)
        else { return false }
        return !space.isLocked
    }

    /// The sites, sorted by name, or nil until the first listing ends.
    private(set) var sites: [StoredSite]?
    private(set) var isComplete = true
    private(set) var removalFailed = false
    private(set) var isRemoving = false

    // MARK: - Initializers

    init(browser: BrowserStore, assignment: BrowserSpaceRuntimeAssignment) {
        self.browser = browser
        workspaceID = browser.profileSettingsBrowser.family.workspaceID
        self.assignment = assignment
    }

    // MARK: - Actions - Listing

    func read() async {
        guard latestRead == nil else { return }
        await refresh()
    }

    private func refresh() async {
        guard isCurrent else { return }
        let request = ReadWebsiteData(
            requestID: UUID(), profileID: assignment.profileID, ephemeral: browser.isPrivateBrowsing, host: nil)
        latestRead = request.requestID
        let read = await core.readWebsiteData(request)
        guard isCurrent, latestRead == request.requestID else { return }
        sites = read?.sites ?? sites ?? []
        isComplete = read?.complete ?? false
    }

    func sites(matching query: String) -> [StoredSite] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return sites ?? [] }
        return (sites ?? []).filter { $0.site.localizedStandardContains(query) }
    }

    func menu(of site: StoredSite) -> WebsiteDataMenu {
        WebsiteDataMenu(profileID: assignment.profileID, ephemeral: browser.isPrivateBrowsing, site: site.site)
    }

    // MARK: - Actions - Confirmation

    func removal() -> SettingsConfirmedCommit? {
        guard isCurrent, !isRemoving else { return nil }
        return try? core.query(
            WebsiteDataRemoval(workspaceID: workspaceID, spaceID: assignment.spaceID, requestID: UUID()))
    }

    func clearing(range: BrowsingDataRange, categories: Set<BrowsingDataCategory>) -> SettingsConfirmedCommit? {
        guard isCurrent, !isRemoving else { return nil }
        return try? core.query(
            BrowsingDataClearing(
                workspaceID: workspaceID, spaceID: assignment.spaceID, requestID: UUID(), range: range,
                categories: Array(categories)))
    }

    // MARK: - Actions - Removing

    func remove(_ site: StoredSite) async {
        guard isCurrent, !isRemoving else { return }
        removalFailed =
            !(await removeData(
                DeleteSiteData(
                    requestID: UUID(), profileID: assignment.profileID, ephemeral: browser.isPrivateBrowsing,
                    hosts: [site.site], categories: BrowsingDataCategory.all.filter(\.clearsBySite))))
    }

    func removeAll(_ request: ClearSpaceBrowsingData) async {
        guard let removed = await clear(request) else { return }
        removalFailed = !removed
    }

    /// The core checks the confirmed scope before touching history or any engine.
    /// Descriptions of open tabs are held only by the local Tidy model.
    func clear(_ request: ClearSpaceBrowsingData) async -> Bool? {
        guard isCurrent, !isRemoving, request.workspaceID == workspaceID,
            request.spaceID == assignment.spaceID, request.profileID == assignment.profileID
        else { return nil }
        if request.categories.contains(where: \.clearsHistory) {
            TabTidying.shared.forgetDescriptions()
        }
        return await removeData(request)
    }

    private func removeData(_ request: some DataDeletionRequest) async -> Bool {
        isRemoving = true
        defer { isRemoving = false }
        let deleted = await core.deleteData(request)
        // A clearing may finish before the first listing comes back. A sheet that
        // never showed the list does not need to request the sites at all.
        if latestRead != nil { await refresh() }
        return deleted
    }
}
