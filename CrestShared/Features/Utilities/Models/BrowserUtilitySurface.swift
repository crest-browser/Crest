import Foundation

/// A utility list a Space shows: its archive, its history, its downloads, or
/// its Library, which lists all three on one timeline. Each surface carries
/// its presentation, the filters it offers and the items it lists. The
/// selected surface is remembered by its name, so a name never changes.
/// Surfaces are equal when their names are.
struct BrowserUtilitySurface: Hashable, Identifiable, Sendable {
    // MARK: - Types

    /// Each platform presents a surface with its own view, so the one place
    /// that builds that view switches over the kind.
    enum Kind: Sendable {
        case archive
        case history
        case downloads
        case library
    }

    // MARK: - Variables

    static let archive = BrowserUtilitySurface(
        kind: .archive,
        name: "archive",
        title: "Archive",
        systemImage: "archivebox",
        searchPrompt: "Search Archive…",
        spaceSearchPrompt: { space in "Search \(space) Archive" },
        emptyTitle: "No Archived Tabs",
        emptyDescription: "Closed and automatically cleaned tabs from this Space appear here.",
        noResults: { query in "No archived tabs in this Space match “\(query)”." },
        filterLabel: "Filter Archive",
        filters: [.all] + BrowserUtilityListFilter.archive,
        items: { request in
            request.archivedTabs.filter { $0.tab.surface != .startPage }.map(BrowserUtilityListItem.archive)
        }
    )
    static let history = BrowserUtilitySurface(
        kind: .history,
        name: "history",
        title: "History",
        systemImage: "clock.arrow.circlepath",
        searchPrompt: "Search History…",
        spaceSearchPrompt: { space in "Search \(space) History" },
        emptyTitle: "No History",
        emptyDescription: "Completed visits from this Space appear here and remain separate from every other Space.",
        noResults: { query in "No history entries in this Space match “\(query)”." },
        filterLabel: "Filter History",
        filters: [.all] + BrowserUtilityListFilter.recent,
        items: { request in request.history.map(BrowserUtilityListItem.history) },
        clearsHistory: true
    )
    static let downloads = BrowserUtilitySurface(
        kind: .downloads,
        name: "downloads",
        title: "Downloads",
        systemImage: "arrow.down.circle",
        searchPrompt: "Search Downloads…",
        spaceSearchPrompt: { space in "Search \(space) Downloads" },
        emptyTitle: "No Downloads",
        emptyDescription: "Downloads from this Space appear here.",
        noResults: { query in "No downloads in this Space match “\(query)”." },
        filterLabel: "Filter Downloads",
        filters: [.all] + BrowserUtilityListFilter.downloads,
        items: { request in request.downloads.map(BrowserUtilityListItem.download) }
    )

    /// Everything the Space keeps on one timeline: its archive, its history
    /// and its downloads. A page closed into the archive is listed once, as
    /// the archived tab that brings it back, rather than again as a visit.
    static let library = BrowserUtilitySurface(
        kind: .library,
        name: "library",
        title: "Library",
        systemImage: "books.vertical",
        searchPrompt: "Search Library…",
        spaceSearchPrompt: { space in "Search \(space) Library" },
        emptyTitle: "Nothing Here Yet",
        emptyDescription: "Pages you visit, tabs you close and files you download in this Space appear here.",
        noResults: { query in "Nothing in this Space matches “\(query)”." },
        filterLabel: "Filter Library",
        filters: [.all] + BrowserUtilityListFilter.recent,
        items: { request in
            let archived = BrowserUtilitySurface.archive.items(in: request)
            let archivedAddresses = Set(request.archivedTabs.compactMap(\.tab.url))
            let visits = request.history.filter { !archivedAddresses.contains($0.url) }
            return archived + visits.map(BrowserUtilityListItem.history)
                + BrowserUtilitySurface.downloads.items(in: request)
        },
        clearsHistory: true,
        sources: [archive, history, downloads]
    )

    /// The lists the switcher offers on their own, in its order.
    static let all = [archive, history, downloads]

    /// The Library and then its lists, in the order its picker offers them.
    static let libraryViews = [library, history, archive, downloads]

    let kind: Kind
    let name: String
    let title: LocalizedStringResource
    let systemImage: String
    let searchPrompt: LocalizedStringResource
    let emptyTitle: LocalizedStringResource
    let emptyDescription: LocalizedStringResource
    let filterLabel: LocalizedStringResource

    /// The filters the surface's menu offers, everything first.
    let filters: [BrowserUtilityListFilter]

    /// The filter menu also offers to clear the Space's history.
    let clearsHistory: Bool

    private let noResults: @Sendable (String) -> LocalizedStringResource
    private let spaceSearchPrompt: @Sendable (String) -> LocalizedStringResource
    private let items: @Sendable (BrowserUtilityListRequest) -> [BrowserUtilityListItem]

    /// The other surfaces whose items this one lists, besides any of its own.
    private let sources: [BrowserUtilitySurface]

    var id: String { name }

    // MARK: - Initializers

    private init(
        kind: Kind,
        name: String,
        title: LocalizedStringResource,
        systemImage: String,
        searchPrompt: LocalizedStringResource,
        spaceSearchPrompt: @escaping @Sendable (String) -> LocalizedStringResource,
        emptyTitle: LocalizedStringResource,
        emptyDescription: LocalizedStringResource,
        noResults: @escaping @Sendable (String) -> LocalizedStringResource,
        filterLabel: LocalizedStringResource,
        filters: [BrowserUtilityListFilter],
        items: @escaping @Sendable (BrowserUtilityListRequest) -> [BrowserUtilityListItem],
        clearsHistory: Bool = false,
        sources: [BrowserUtilitySurface] = []
    ) {
        self.kind = kind
        self.name = name
        self.title = title
        self.systemImage = systemImage
        self.searchPrompt = searchPrompt
        self.spaceSearchPrompt = spaceSearchPrompt
        self.emptyTitle = emptyTitle
        self.emptyDescription = emptyDescription
        self.noResults = noResults
        self.filterLabel = filterLabel
        self.filters = filters
        self.items = items
        self.clearsHistory = clearsHistory
        self.sources = sources
    }

    // MARK: - Actions - Lookup

    static func named(_ name: String?) -> BrowserUtilitySurface? {
        libraryViews.first { $0.name == name }
    }

    /// Whether this surface lists `list`'s items: its own, or a source's.
    func reads(_ list: BrowserUtilitySurface) -> Bool {
        self == list || sources.contains(list)
    }

    // MARK: - Actions - Presentation

    func noResultsDescription(matching query: String) -> LocalizedStringResource {
        noResults(query)
    }

    /// The prompt of a search that names the Space it searches, beside that
    /// Space's crest.
    func searchPrompt(in spaceName: String) -> LocalizedStringResource {
        spaceSearchPrompt(spaceName)
    }

    /// The items the surface lists from `request`, before search and filters.
    func items(in request: BrowserUtilityListRequest) -> [BrowserUtilityListItem] {
        items(request)
    }

    // MARK: - Actions - Equality

    static func == (lhs: BrowserUtilitySurface, rhs: BrowserUtilitySurface) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}
