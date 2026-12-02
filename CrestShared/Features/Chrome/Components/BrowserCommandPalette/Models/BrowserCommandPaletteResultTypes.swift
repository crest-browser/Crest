import Foundation

/// One row the palette shows, at its place in keyboard order.
struct BrowserCommandPaletteItem: Identifiable, Equatable, Sendable {
    // MARK: - Variables

    let index: Int
    let ranked: PaletteRankedRow

    var row: PaletteRow { ranked.row }

    var id: String { ranked.id }
}

/// The rows of one section of the palette, in the core's order.
struct BrowserCommandPaletteGroup: Identifiable, Equatable, Sendable {
    // MARK: - Variables

    let section: PaletteSection
    let items: [BrowserCommandPaletteItem]

    var id: PaletteSection { section }

    // MARK: - Actions - Grouping

    /// The groups of `answer`, numbering their rows in the order the palette
    /// steps through them.
    static func groups(of answer: PaletteFrame) -> [Self] {
        var index = 0
        return answer.groups.map { group in
            BrowserCommandPaletteGroup(
                section: group.section,
                items: group.rows.map { row in
                    defer { index += 1 }
                    return BrowserCommandPaletteItem(index: index, ranked: row)
                })
        }
    }
}
