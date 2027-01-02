import Foundation

/// Which of a Space's lists a request shows: its view, filters and search.
/// A list's rows change in place as what it lists changes, but another
/// list's rows never turn into its own: each list is drawn afresh, so a long
/// one never measures every row it gains on its way in.
struct BrowserUtilityListing: Hashable, Sendable {
    let surface: BrowserUtilitySurface
    let chips: [LibraryChip]
    let searchText: String
}

/// What a utility list asks the core for, and the Space's contents the answer
/// depends on, so the list asks again whenever one of them changes.
struct BrowserUtilityListRequest: Equatable, Sendable {
    let surface: BrowserUtilitySurface
    let assignment: BrowserSpaceRuntimeAssignment
    private(set) var draft: LibraryDraft?
    var searchText: String { draft?.searchText ?? "" }
    var chips: [LibraryChip] { draft?.chips ?? [] }
    /// A locked Space's list never asks the core for rows, so no title or
    /// address the lock withholds is ever read into the list.
    let isUnlocked: Bool
    private let archiveRevision: UInt64
    private let historyRevisions: [SpaceHistoryRevision]
    let downloadRevision: UInt64

    @MainActor
    init(
        surface: BrowserUtilitySurface,
        space: SpaceModel,
        state: CoreState,
        draft: LibraryDraft? = nil,
        isUnlocked: Bool = true
    ) {
        let assignment = BrowserSpaceRuntimeAssignment(space: space)
        self.surface = surface
        self.assignment = assignment
        self.draft = draft
        self.isUnlocked = isUnlocked
        archiveRevision = isUnlocked && surface.readsArchive ? space.archive.revision : 0
        historyRevisions = isUnlocked && surface.readsHistory ? space.groupHistoryRevisions : []
        downloadRevision =
            isUnlocked && surface.readsDownloads ? state.downloadListRevisions[assignment.profileID] ?? 0 : 0
    }

    /// Whether rows prepared for `other` may stand in for this request's
    /// while its own are prepared: both list the same Space, so another of
    /// its lists can show for a moment, but never another Space's rows.
    func hasSamePresentationOwnership(
        as other: BrowserUtilityListRequest
    ) -> Bool {
        isUnlocked && other.isUnlocked && assignment == other.assignment
    }

    /// Only plain, unlocked rows can warm a future presentation.
    var preview: Self? {
        guard isUnlocked, searchText.isEmpty, chips.isEmpty else { return nil }
        var request = self
        request.draft = nil
        return request
    }

    /// Which of its Space's lists this request shows.
    var listing: BrowserUtilityListing {
        BrowserUtilityListing(surface: surface, chips: chips, searchText: searchText)
    }

    /// Whether `other` shows the same view of the same Space under the same
    /// filters, whatever it searches for.
    func showsSameView(as other: BrowserUtilityListRequest) -> Bool {
        assignment == other.assignment && surface == other.surface && chips == other.chips
    }
}
