import SwiftUI

// MARK: - Layout

extension BrowserRootModel {
    /// The window's chrome as its layout gives it: the person's own, or the
    /// one their settings describe.
    var layoutPlan: BrowserLayoutPlan {
        BrowserLayoutPlan(browser.core.state.deviceLayout).measured(by: browser.core)
    }

    /// Where the window's layout stands at the window's size, as the core
    /// places it: which rows each bar stands its pieces in, and what a top
    /// bar holds in the window's corner. Nil until the window has a size.
    var windowPlacement: WindowPlacement? {
        let size = chrome.windowSize
        guard size.width > 0, size.height > 0, let layout = browser.core.state.deviceLayout else { return nil }
        let facts = WindowFacts(
            width: size.width, height: size.height, sidebarWidth: sidebarWidth,
            sidebarShown: chrome.columnVisibility != .detailOnly,
            sidebarDocked: sidebarPresentation.reservesSidebarWidth, pageOnly: chrome.showsPageOnly,
            revealsTop: chrome.revealsTopBar, revealsBottom: chrome.revealsBottomBar,
            revealsSecondary: chrome.revealsSecondarySide, columnGap: BrowserLayoutGrid.spacedGap,
            pageFrame: BrowserChromeAppearance.device(windowCornerRadius: nil).frameWidth, pageBesideSide: 0,
            cornerRadius: BrowserLayoutPlan.chipRadius)
        return try? browser.core.query(PlaceWindow(layout: layout, facts: facts))
    }

    /// Whether the sidebar stands docked beside the page, so the page draws
    /// no frame of its own along that edge. A layout without a side holds
    /// no sidebar there, and the page keeps its frame all round.
    var sidebarDocksBesidePage: Bool {
        layoutPlan.primary != nil && sidebarPresentation.reservesSidebarWidth
    }

    /// Whether the window shows the pane Library and Downloads open in: the
    /// sidebar's Space pager, while the layout mounts it and keeps it on
    /// show, or the Library's own sidebar, where the layout mounts no pager.
    var showsUtilityPane: Bool {
        let plan = layoutPlan
        guard !plan.libraryStandsAlone else { return true }
        return sidebarPresentation != .collapsed
    }
}
