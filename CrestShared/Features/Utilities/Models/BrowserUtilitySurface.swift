import Foundation

/// A utility list a Space shows: its archive, its history, its downloads, or
/// its Library, which lists all three on one timeline. The core's
/// `UtilitySurface` gives its words, symbol and filters and answers what it
/// lists; this adds what only the Apple apps draw. The selected surface is
/// remembered by its name, so a name never changes. Surfaces are equal when
/// their names are.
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
        core: .archive,
        spaceSearchPrompt: { space in "Search \(space) Archive" }
    )
    static let history = BrowserUtilitySurface(
        kind: .history,
        core: .history,
        spaceSearchPrompt: { space in "Search \(space) History" }
    )
    static let downloads = BrowserUtilitySurface(
        kind: .downloads,
        core: .downloads,
        spaceSearchPrompt: { space in "Search \(space) Downloads" }
    )

    /// Everything the Space keeps on one timeline: its archive, its history
    /// and its downloads.
    static let library = BrowserUtilitySurface(
        kind: .library,
        core: .library,
        spaceSearchPrompt: { space in "Search \(space) Library" },
        sources: [archive, history, downloads]
    )

    /// The lists the switcher offers on their own, in its order.
    static let all = [archive, history, downloads]

    /// The Library and then its lists, in the order its picker offers them.
    static let libraryViews = [library, history, archive, downloads]

    let kind: Kind
    /// The core's surface, which answers what the list shows.
    let core: UtilitySurface

    private let spaceSearchPrompt: @Sendable (String) -> LocalizedStringResource

    /// The other surfaces whose items this one lists, besides any of its own.
    private let sources: [BrowserUtilitySurface]

    var id: String { name }
    var name: String { core.name }
    var title: LocalizedStringResource { core.title }
    var systemImage: String { core.symbol }
    var searchPrompt: LocalizedStringResource { core.searchPrompt }
    var filterLabel: LocalizedStringResource { core.filterLabel }

    /// The filters the surface's menu offers, everything first.
    var filters: [UtilityFilter] { core.filters }

    /// The filter menu also offers to clear the Space's history.
    var clearsHistory: Bool { core.clearsHistory }

    // MARK: - Initializers

    private init(
        kind: Kind,
        core: UtilitySurface,
        spaceSearchPrompt: @escaping @Sendable (String) -> LocalizedStringResource,
        sources: [BrowserUtilitySurface] = []
    ) {
        self.kind = kind
        self.core = core
        self.spaceSearchPrompt = spaceSearchPrompt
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

    /// The prompt of a search that names the Space it searches, beside that
    /// Space's crest.
    func searchPrompt(in spaceName: String) -> LocalizedStringResource {
        spaceSearchPrompt(spaceName)
    }

    /// `filter` when this surface offers it, and otherwise the filter that
    /// shows everything, as the core reads it.
    func offered(_ filter: UtilityFilter) -> UtilityFilter {
        filters.contains(filter) ? filter : .everything
    }

    // MARK: - Actions - Equality

    static func == (lhs: BrowserUtilitySurface, rhs: BrowserUtilitySurface) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}
