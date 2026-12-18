import AppKit
import SwiftUI

// MARK: - Sidebar Floor

extension BrowserRootModel {
    /// The narrowest any sidebar draws: five of its columns, for the
    /// window's buttons, back, forward and reload.
    @MainActor static var leastSidebarWidth: CGFloat {
        BrowserLayoutGrid.floor(columns: 5, gap: BrowserLayoutGrid.spacedGap)
    }

    /// The narrowest a person drags the sidebar: as narrow as keeps every
    /// piece of its widest row of buttons on its columns. Today's sidebar
    /// keeps six, for its toggle too. Nil where the sidebar keeps the width
    /// its layout gives it.
    var sidebarFloor: CGFloat? {
        guard let plan = layoutPlan else {
            return BrowserLayoutGrid.floor(columns: BrowserLayoutGrid.standardCount, gap: BrowserLayoutGrid.spacedGap)
        }
        guard let primary = plan.primary, !primary.isRail else { return nil }
        return plan.dragFloor(of: primary)
    }

    /// Says the sidebar met its floor: it shakes, and the trackpad taps.
    func sidebarHitFloor() {
        sidebarFloorHits += 1
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }
}
