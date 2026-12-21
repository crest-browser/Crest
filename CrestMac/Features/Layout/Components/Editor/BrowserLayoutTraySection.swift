import SwiftUI

/// A group of components in the layout editor's tray, which each
/// component's renderer names as its own: what the page shows, the tabs,
/// the Spaces and the rest down the components, and the commands, each a
/// button, in a section of their own that a search narrows.
@MainActor
final class BrowserLayoutTraySection: Identifiable {
    // MARK: - Static Variables

    /// The address field and the extensions pinned beside it.
    static let page = BrowserLayoutTraySection(title: "Page", tileWidth: 200)
    static let tabs = BrowserLayoutTraySection(title: "Tabs", tileWidth: 200)
    static let spaces = BrowserLayoutTraySection(title: "Spaces", tileWidth: 200)
    /// The widgets and the room that pushes pieces apart.
    static let extras = BrowserLayoutTraySection(title: "Extras", tileWidth: 200)
    /// Every button that runs a command, which a search narrows as they
    /// grow in number.
    static let commands = BrowserLayoutTraySection(title: "Commands", tileWidth: 84, isSearchable: true)

    /// The groups down the components, in the order the tray shows them.
    static let components: [BrowserLayoutTraySection] = [.page, .tabs, .spaces, .extras]

    // MARK: - Variables

    let title: LocalizedStringResource
    /// The narrowest a tile of the section gets.
    let tileWidth: CGFloat
    /// Whether a search narrows the section.
    let isSearchable: Bool

    // MARK: - Initializers

    private init(title: LocalizedStringResource, tileWidth: CGFloat, isSearchable: Bool = false) {
        self.title = title
        self.tileWidth = tileWidth
        self.isSearchable = isSearchable
    }

    // MARK: - Actions - Reading

    /// The kinds of `kinds` the section holds, in their order.
    func kinds(of kinds: [LayoutPieceKind]) -> [LayoutPieceKind] {
        kinds.filter { BrowserLayoutComponentRegistry.traySection(of: $0) === self }
    }

    /// The kinds of `kinds` the section holds that `search` finds by name
    /// or by what they do, every one while it is empty.
    func kinds(of kinds: [LayoutPieceKind], matching search: String) -> [LayoutPieceKind] {
        let search = search.trimmingCharacters(in: .whitespaces)
        return self.kinds(of: kinds).filter { kind in
            search.isEmpty || String(localized: kind.title).localizedStandardContains(search)
                || String(localized: kind.summary).localizedStandardContains(search)
        }
    }
}
