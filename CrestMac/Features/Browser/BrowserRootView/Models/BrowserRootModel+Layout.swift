import SwiftUI

// MARK: - Layout

extension BrowserRootModel {
    /// The window's chrome as its layout gives it: the person's own, or the
    /// one their settings describe.
    var layoutPlan: BrowserLayoutPlan {
        BrowserLayoutPlan(browser.core.state.deviceLayout)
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
