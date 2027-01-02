extension LayoutPieceRole {
    /// What the pager can hold still as it slides between Spaces in a group.
    var sharing: SpaceSidebarBands.Sharing {
        switch member {
        case .windowControls, .command, .spaceSwitcher, .widgetDeck, .emptyRoom, .pinnedCells: .group
        case .pinnedTiles: .pins
        case .addressField, .tabList, .spaceSelector: .none
        }
    }
}
