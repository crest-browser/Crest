import Foundation

extension LayoutEditFacts {
    // MARK: - Static Variables

    /// What the core's layout edits need of this Mac: the gap the person's
    /// columns stand apart, and their pinned tiles' rows at their sizes.
    @MainActor static var current: LayoutEditFacts {
        let pins = BrowserPinnedTabReorderLayout(ids: []).applyingPreferences(width: .infinity, touch: false)
        return LayoutEditFacts(
            columnGap: Double(BrowserLayoutGrid.spacedGap),
            pinRows: LayoutPinRows(
                requested: pins.requestedColumns, minimumTileWidth: Double(pins.minimumTileWidth),
                tileSpacing: Double(pins.tileSpacing), tileInset: Double(BrowserLayoutPlan.tileInset)))
    }
}
