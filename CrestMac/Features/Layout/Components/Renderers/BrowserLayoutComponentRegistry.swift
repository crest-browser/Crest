import SwiftUI

/// The renderer each role of piece draws with. The core's role names its
/// own through the role's visitor, so a role the core adds fails to compile
/// until the Mac has a renderer for it, and a new kind of component is a
/// renderer of its own and its entry here.
enum BrowserLayoutComponentRegistry: View {
    case windowControls(BrowserLayoutWindowButtonsRenderer)
    case command(BrowserLayoutCommandRenderer)
    case addressField(BrowserLayoutAddressFieldRenderer)
    case pinnedTiles(BrowserLayoutPinnedTabsRenderer)
    case pinnedCells(BrowserLayoutPinnedExtensionsRenderer)
    case tabList(BrowserLayoutOpenTabsRenderer)
    case spaceSwitcher(BrowserLayoutSpaceSwitcherRenderer)
    case spaceSelector(BrowserLayoutSpaceSelectorRenderer)
    case widgetDeck(BrowserLayoutWidgetsRenderer)
    case emptyRoom(BrowserLayoutFlexibleSpaceRenderer)

    // MARK: - Initializers

    /// The renderer of the role of the piece `slot` holds.
    init(slot: BrowserLayoutComponentSlot) {
        self = slot.piece.kind.role.visit(with: Entries(slot: slot))
    }

    // MARK: - Actions - Presentation

    var body: some View {
        // Each case draws its renderer as it is, so SwiftUI keeps each
        // renderer's own type.
        switch self {
        case .windowControls(let renderer): renderer
        case .command(let renderer): renderer
        case .addressField(let renderer): renderer
        case .pinnedTiles(let renderer): renderer
        case .pinnedCells(let renderer): renderer
        case .tabList(let renderer): renderer
        case .spaceSwitcher(let renderer): renderer
        case .spaceSelector(let renderer): renderer
        case .widgetDeck(let renderer): renderer
        case .emptyRoom(let renderer): renderer
        }
    }

    // MARK: - Types

    /// One entry for each of the core's roles: the renderer that draws a
    /// piece of it in `slot`.
    private struct Entries: LayoutPieceRoleVisitor {
        let slot: BrowserLayoutComponentSlot

        func windowControls() -> BrowserLayoutComponentRegistry { .windowControls(.init(slot: slot)) }
        func command() -> BrowserLayoutComponentRegistry { .command(.init(slot: slot)) }
        func addressField() -> BrowserLayoutComponentRegistry { .addressField(.init(slot: slot)) }
        func pinnedTiles() -> BrowserLayoutComponentRegistry { .pinnedTiles(.init(slot: slot)) }
        func pinnedCells() -> BrowserLayoutComponentRegistry { .pinnedCells(.init(slot: slot)) }
        func tabList() -> BrowserLayoutComponentRegistry { .tabList(.init(slot: slot)) }
        func spaceSwitcher() -> BrowserLayoutComponentRegistry { .spaceSwitcher(.init(slot: slot)) }
        func spaceSelector() -> BrowserLayoutComponentRegistry { .spaceSelector(.init(slot: slot)) }
        func widgetDeck() -> BrowserLayoutComponentRegistry { .widgetDeck(.init(slot: slot)) }
        func emptyRoom() -> BrowserLayoutComponentRegistry { .emptyRoom(.init(slot: slot)) }
    }
}
