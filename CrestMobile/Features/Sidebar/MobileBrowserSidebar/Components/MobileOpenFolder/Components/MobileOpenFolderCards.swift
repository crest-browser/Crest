import SwiftUI

/// What an open tab group holds, as cards in the order the core lists them:
/// the group's own list, laid out as the Space's open tabs are in a grid, and
/// a place a drag moves among as it does there.
struct MobileOpenFolderCards: View {
    // MARK: - Variables

    let items: [BrowserSidebarListItem]
    let folder: FolderStateModel
    let context: BrowserSidebarListContext
    let layout: MobileOpenFolderLayout
    /// What the cards come out of, or nil for a group that opens in place.
    let passage: MobileOpenFolderPassage?
    let isOpen: Bool
    /// How far the panel is scrolled as the cards start on their way.
    let scrollOffset: CGFloat

    @Environment(BrowserSidebarInteractionState.self) private var sidebarInteraction

    // MARK: - Actions - Presentation

    var body: some View {
        let tabIDs = context.space.tabIDs(inFolder: folder.id)
        LazyVGrid(
            columns: Array(
                repeating: GridItem(.fixed(layout.cards.cardWidth), spacing: layout.cards.spacing),
                count: layout.cards.columnCount),
            spacing: layout.cards.spacing
        ) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                BrowserSidebarListRow(item: item, context: context)
                    .equatable()
                    .environment(\.browserTabCard, layout.card)
                    .modifier(flight(of: item, at: index, among: tabIDs))
            }
        }
        .frame(width: layout.cards.width)
        .modifier(
            MobileOpenFolderCardsDrop(
                items: items, folder: folder, space: context.space, cards: layout.cards,
                state: sidebarInteraction.sidebarReorderState, isActive: isOpen)
        )
        .crestCollectionMotion(ids: items.map(\.collectionMotionID))
        .environment(\.browserInteractionCapabilities, context.capabilities)
        .environment(\.browserOpenTabsCards, layout.cards)
    }

    /// The way of the card at `index`, which stands for `item`, from the small
    /// picture of its first tab. The group's card shows its tabs in the order
    /// of `tabIDs`, those of a Split View and of a folder inside included.
    private func flight(
        of item: BrowserSidebarListItem, at index: Int, among tabIDs: [UUID]
    ) -> MobileOpenFolderCardFlight {
        let place = firstTabID(of: item).flatMap { tabIDs.firstIndex(of: $0) } ?? index
        return MobileOpenFolderCardFlight(
            isOpen: isOpen, picture: passage?.picture(at: place),
            showsPicture: passage?.showsPicture(at: place) ?? true,
            rest: layout.cardFrame(at: index, scrolledBy: scrollOffset), headHeight: layout.card.headHeight)
    }

    private func firstTabID(of item: BrowserSidebarListItem) -> UUID? {
        item.firstTabID ?? item.id.folderID.flatMap { context.space.tabIDs(inFolder: $0).first }
    }
}

/// Has a drag move among the group's cards while the group is open.
private struct MobileOpenFolderCardsDrop: ViewModifier {
    let items: [BrowserSidebarListItem]
    let folder: FolderStateModel
    let space: SpaceModel
    let cards: BrowserOpenTabsCards
    let state: BrowserSidebarReorderState
    let isActive: Bool

    func body(content: Content) -> some View {
        if let tiles = cards.carryTiles {
            content.browserSidebarReorderCards(
                items, in: .tabs(placement: folder.location, folderID: folder.id),
                of: BrowserSpaceRuntimeAssignment(space: space), state: state, arrangement: cards.carry, tiles: tiles,
                isActive: isActive)
        } else {
            content
        }
    }
}
