//
//  SpaceSidebarExtensionCells.swift
//  CrestMac
//

import SwiftUI

/// A Space's pinned extensions above its tabs, in a sidebar that follows the
/// person's settings: a cell each, as the layout's Pinned Extensions piece
/// stands them down a side, so the window looks as the layout editor draws
/// its default layout. They take no room while the Space pins none.
struct SpaceSidebarExtensionCells: View {
    // MARK: - Variables

    let space: SpaceModel
    let browser: BrowserStore
    let pages: BrowserPagePool

    /// How wide the sidebar stands, which sets its columns.
    @State private var width: CGFloat = 0

    /// The page of the Space's shown tab, which its extensions run on.
    private var page: BrowserPage? {
        guard let tabID = browser.selectedTabID(in: space.id) else { return nil }
        return pages.activePage(
            matching: BrowserTabRuntimeAssignment(tabID: tabID, spaceID: space.id, profileID: space.profileID))
    }

    /// How the pins stand: as many to a row as the sidebar has columns, a
    /// cell each, the columns' spacing apart, where the person aligns them.
    private var arrangement: BrowserPinnedExtensionArrangement {
        let grid = BrowserLayoutGrid(width: width)
        return BrowserPinnedExtensionArrangement(
            tile: CGSize(width: grid.column, height: BrowserLayoutPlan.unit), spacing: grid.gap, wraps: true,
            holds: 0, alignment: BrowserDeviceAppearanceStore.shared.pinnedExtensionAlignment)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let page = page
        let holdsPins = BrowserEngineLayoutExtensions.pinCount(in: space, page: page, browser: browser) > 0
        BrowserEngineLayoutExtensions(space: space, page: page, browser: browser, arrangement: arrangement)
            .padding(.horizontal, BrowserLayoutGrid.inset)
            .padding(.top, holdsPins ? BrowserSidebarMetrics.topSectionGap : 0)
            // Pinned tabs below hold the same gap above themselves.
            .padding(
                .bottom,
                holdsPins && space.pinSource.sidebar.section(.pinned).isEmpty ? BrowserSidebarMetrics.topSectionGap : 0
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { measured in
                width = measured
            }
    }
}
