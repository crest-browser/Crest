import Foundation

// MARK: - Types

/// A request the core answered, and its answer.
struct BrowserUtilityLoadedList {
    let request: BrowserUtilityListRequest
    let answer: BrowserUtilityListAnswer
}

/// What a window's Library lists show: it asks the core for each list, warms
/// the views beside the one shown, and keeps only plain previews, so switching
/// views and reopening the Library show their rows at once. A request carries
/// the revisions of what it lists, so changed data never meets an old answer.
///
/// The answers go with the window, and a Space's go when it locks.
@MainActor
final class BrowserUtilityListModel {
    // MARK: - Static Variables

    /// How long typing rests before the list asks the core for a new search.
    private static let searchDebounce = Duration.milliseconds(60)

    /// How long an offscreen Space waits before asking the core for a surface
    /// change, so rapid clicks between Library tabs spend zero work on Spaces
    /// outside the viewport.
    private static let offscreenDeferral = Duration.milliseconds(250)

    /// How many answers the window keeps.
    private static let capacity = 24

    // MARK: - Variables

    private let core: CrestCore
    private let workspaceID: UUID
    /// Read-only previews, the latest used last.
    private var lists: [BrowserUtilityLoadedList] = []
    /// The requests being warmed, each asked for once.
    private var warming: [BrowserUtilityListRequest] = []
    /// How often answers were cleared, so one asked for before a clear and
    /// given after it is not kept.
    private var clears = 0

    // MARK: - Initializers

    /// The lists of a window that shows workspace `workspaceID` of `core`.
    init(workspaceID: UUID, core: CrestCore) {
        self.core = core
        self.workspaceID = workspaceID
    }

    // MARK: - Actions - Loading

    /// Asks the core for `request`'s list away from the main thread and shows
    /// it, then asks again each time the answer says time alone changes it.
    /// `shown` is the request whose rows show until then.
    func load(
        _ request: BrowserUtilityListRequest, in space: SpaceModel, downloads: [DownloadState],
        isVisibleSpace: Bool, replacing shown: BrowserUtilityListRequest?,
        show: @MainActor (BrowserUtilityLoadedList) -> Void
    ) async {
        if !isVisibleSpace {
            try? await Task.sleep(for: Self.offscreenDeferral)
            guard !Task.isCancelled else { return }
        }
        if request.draft == nil, let kept = list(for: request) {
            if shown != request { show(kept) }
            if isVisibleSpace { warmOtherViews(than: request, in: space, downloads: downloads) }
            guard await Self.waitForRefresh(of: kept) else { return }
        } else if let shown, !request.searchText.isEmpty, shown.searchText != request.searchText {
            try? await Task.sleep(for: Self.searchDebounce)
        }
        while !Task.isCancelled {
            guard let loaded = await ask(request, priority: isVisibleSpace ? .userInitiated : .utility) else { return }
            show(loaded)
            if isVisibleSpace { warmOtherViews(than: request, in: space, downloads: downloads) }
            guard await Self.waitForRefresh(of: loaded) else { return }
        }
    }

    /// Asks the core for `request`'s list and keeps the answer; nil when the
    /// task was cancelled meanwhile.
    private func ask(_ request: BrowserUtilityListRequest, priority: TaskPriority) async -> BrowserUtilityLoadedList? {
        let clearsBefore = clears
        let loading = Task.detached(priority: priority) { [core, workspaceID] in
            BrowserUtilityListAnswer.load(request, workspaceID: workspaceID, from: core)
        }
        let answer = await withTaskCancellationHandler {
            await loading.value
        } onCancel: {
            loading.cancel()
        }
        guard !Task.isCancelled else { return nil }
        let loaded = BrowserUtilityLoadedList(request: request, answer: answer)
        if clears == clearsBefore { keep(loaded) }
        return loaded
    }

    /// Waits until time alone changes `list`. False when it never does, or
    /// the task was cancelled first.
    private static func waitForRefresh(of list: BrowserUtilityLoadedList) async -> Bool {
        guard let refreshesAt = list.answer.refreshesAt else { return false }
        try? await Task.sleep(for: .seconds(max(refreshesAt.timeIntervalSinceNow, 0.1)))
        return !Task.isCancelled
    }

    /// Gently warms the Space's other Library views, one after another at low
    /// priority, so clicking between `All`, `History`, `Archive` and
    /// `Downloads` shows their rows at once.
    private func warmOtherViews(
        than request: BrowserUtilityListRequest, in space: SpaceModel, downloads: [DownloadState]
    ) {
        guard request.draft != nil, request.preview != nil else { return }
        let pending = BrowserUtilitySurface.libraryViews.filter { $0 != request.surface }.map {
            BrowserUtilityListRequest(surface: $0, space: space, downloads: downloads)
        }.filter { !warming.contains($0) && list(for: $0) == nil }
        guard !pending.isEmpty else { return }
        warming += pending
        Task(priority: .utility) {
            // A clear takes its Space's requests out of `warming`.
            for request in pending where warming.contains(request) {
                _ = await ask(request, priority: .utility)
                warming.removeAll { $0 == request }
            }
        }
    }

    // MARK: - Actions - Keeping

    /// The answer kept for `request`, unless time has changed it since.
    func list(for request: BrowserUtilityListRequest) -> BrowserUtilityLoadedList? {
        guard let index = lists.firstIndex(where: { $0.request == request }) else { return nil }
        let list = lists.remove(at: index)
        if let refreshesAt = list.answer.refreshesAt, refreshesAt <= Date() { return nil }
        lists.append(list)
        return list
    }

    private func keep(_ list: BrowserUtilityLoadedList) {
        // Never keep a search, a filter, or the action that deletes the
        // records in an old visit. A new visit must get its own review.
        guard let request = list.request.preview else { return }
        var preview = list.answer
        preview.review = nil
        lists.removeAll { $0.request.assignment == request.assignment && $0.request.surface == request.surface }
        lists.append(BrowserUtilityLoadedList(request: request, answer: preview))
        if lists.count > Self.capacity { lists.removeFirst(lists.count - Self.capacity) }
    }

    /// Forgets what Space `spaceID` lists, and what is still being asked for
    /// it, once it locks.
    func clear(for spaceID: UUID) {
        clears += 1
        lists.removeAll { $0.request.assignment.spaceID == spaceID }
        warming.removeAll { $0.assignment.spaceID == spaceID }
    }

    /// Forgets what every Space lists, once the window's session goes.
    func clear() {
        clears += 1
        lists.removeAll()
        warming.removeAll()
    }
}
