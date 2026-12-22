import CoreGraphics
import Foundation

/// A group of components as the layout editor's tray lists it: the core's
/// group, its members in the core's order, each a tile at least as wide as
/// its group's tiles get.
extension LayoutPieceGroup {
    // MARK: - Variables

    /// The narrowest a tile of the group gets: a button's, where every
    /// member is a button, or else a piece's, which shows what it holds.
    var tileWidth: CGFloat {
        members.allSatisfy { $0.controlUnits != nil } ? 84 : 200
    }

    // MARK: - Actions - Reading

    /// The members `search` finds by name or by what they do, every one
    /// while it is empty.
    func members(matching search: String) -> [LayoutPieceKind] {
        let search = search.trimmingCharacters(in: .whitespaces)
        return members.filter { kind in
            search.isEmpty || String(localized: kind.title).localizedStandardContains(search)
                || String(localized: kind.summary).localizedStandardContains(search)
        }
    }
}
