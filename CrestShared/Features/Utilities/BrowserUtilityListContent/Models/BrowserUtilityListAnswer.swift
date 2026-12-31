import Foundation

/// What a utility list shows once the core has answered for it: its
/// sections, or why it is empty, and when time alone changes it.
struct BrowserUtilityListAnswer: Sendable {
    // MARK: - Variables

    private(set) var fitsPreview = true
    var review: LibraryClearOffer?
    var next: UtilityList?
    private(set) var sections: [BrowserUtilityListSection]
    /// Why the list is empty, when it lists nothing.
    let empty: UtilityListEmpty?
    /// The next moment the list changes with time alone, such as at
    /// midnight, when its headings move a day.
    let refreshesAt: Date?

    // MARK: - Initializers

    /// The answer the core gave.
    init(_ answer: UtilityListAnswer) {
        switch answer {
        case .utilityListEmpty(let empty):
            review = nil
            sections = []
            self.empty = empty
            refreshesAt = empty.refreshesAt
        case .utilityListSections(let listed):
            fitsPreview = listed.fitsPreview
            review = listed.review
            next = listed.next
            sections = listed.sections.map(BrowserUtilityListSection.init)
            empty = nil
            refreshesAt = listed.refreshesAt
        }
    }

    /// The list of a Space whose contents are withheld, which says only what
    /// `surface` lists.
    private init(withholding surface: BrowserUtilitySurface) {
        review = nil
        sections = []
        empty = UtilityListEmpty(
            surface: surface, refreshesAt: nil, symbol: surface.systemImage,
            title: String(localized: surface.emptyTitle),
            description: String(localized: surface.emptyDescription))
        refreshesAt = nil
    }

    // MARK: - Actions - Loading

    @concurrent
    static func load(
        _ request: BrowserUtilityListRequest, workspaceID: UUID, from core: CrestCore
    ) async -> BrowserUtilityListAnswer {
        guard request.isUnlocked else { return BrowserUtilityListAnswer(withholding: request.surface) }
        let now = Date()
        let calendar = Calendar.autoupdatingCurrent
        let midnight = calendar.startOfDay(for: now)
        // The calendar's next day, which a daylight saving change makes 23 or 25 hours away.
        let nextMidnight = calendar.date(byAdding: .day, value: 1, to: midnight) ?? midnight.addingTimeInterval(86_400)
        let query = UtilityList(
            workspaceID: workspaceID, spaceID: request.assignment.spaceID, surface: request.surface,
            now: now,
            localMidnight: midnight, nextLocalMidnight: nextMidnight,
            utcOffsetMinutes: calendar.timeZone.secondsFromGMT(for: now) / 60, visit: request.draft?.visit, page: nil)
        return await load(query, from: core)
    }

    @concurrent
    static func load(_ query: UtilityList, from core: CrestCore) async -> Self {
        guard let answer = try? core.query(query) else { return Self(withholding: query.surface) }
        var result = Self(answer)
        while !Task.isCancelled, let next = result.next, next.page?.isRestoring == true {
            guard let page = try? core.query(next) else { break }
            result.append(Self(page))
        }
        return result
    }

    mutating func append(_ page: Self) {
        fitsPreview = false
        next = page.next
        if let first = page.sections.first, first.id == sections.last?.id {
            sections[sections.count - 1].append(first)
            sections.append(contentsOf: page.sections.dropFirst())
        } else {
            sections.append(contentsOf: page.sections)
        }
    }
}
