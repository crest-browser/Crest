import SwiftUI

/// Where a list that moves the selection between its rows says what each row
/// draws of it, and hears where those rows lie. The pinned tiles above the
/// list take part in it while the list leads them.
///
/// Each tab's look is observed on its own, so the selection leaving one row
/// for another redraws those two and no list.
@MainActor
final class BrowserSidebarSelectionStage {
    // MARK: - Types

    @MainActor
    @Observable
    fileprivate final class Row: BrowserStoreFirstObservable {
        var look: BrowserSidebarRowLook {
            get { observed(\.lookStorage, as: \.look) }
            set { publish(newValue, into: \.lookStorage, as: \.look) }
        }
        @ObservationIgnored private(set) var lookStorage = BrowserSidebarRowLook.resting
        #if os(macOS)
            /// Where the tab's pinned tile shows the moving selection.
            @ObservationIgnored weak var tileUnderlay: BrowserSidebarTileUnderlay.PlatformView?
        #endif
    }

    /// Whether the list leads the pinned tiles.
    @MainActor
    @Observable
    fileprivate final class Tiles: BrowserStoreFirstObservable {
        /// The tiles another Space's shown tab has selected, or nil while
        /// the list leads no tile.
        var shownElsewhere: Set<UUID>? {
            get { observed(\.shownElsewhereStorage, as: \.shownElsewhere) }
            set { publish(newValue, into: \.shownElsewhereStorage, as: \.shownElsewhere) }
        }
        @ObservationIgnored private var shownElsewhereStorage: Set<UUID>?
    }

    // MARK: - Static Variables

    /// How many rows of tabs that are gone the stage keeps before it lets go
    /// of them.
    private static let staleRowAllowance = 64

    // MARK: - Variables

    private var rows: [UUID: Row] = [:]
    private let tiles = Tiles()
    /// Told as a tab's row draws a look, in the update that draws it.
    var rowDidDraw: ((UUID, BrowserSidebarRowLook) -> Void)?
    /// Told that a row inside a folder or a split, or a pinned tile, was laid
    /// out elsewhere, or went away.
    var rowDidMove: ((BrowserSidebarReorderItemID) -> Void)?
    /// The editor belongs to the real row, even while the selection carries
    /// a picture of it at the edge.
    var willEditRow: ((UUID) -> Void)?
    /// Told that a tab's row no longer shows its rename field, in the update
    /// that takes the field away.
    var rowDidEndRenaming: ((UUID) -> Void)?
    /// The tab whose row shows its rename field, unobserved.
    private(set) var renamingTabID: UUID?

    // MARK: - Actions - Reading

    /// What the row of `tabID` draws. Reading it observes that row alone.
    func look(of tabID: UUID) -> BrowserSidebarRowLook {
        let look = row(of: tabID).look
        rowDidDraw?(tabID, look)
        return look
    }

    /// What the row of `tabID` was last asked to draw, unobserved.
    func askedLook(of tabID: UUID) -> BrowserSidebarRowLook {
        rows[tabID]?.lookStorage ?? .resting
    }

    /// What the pinned tile of `tabID` draws, or nil while the list leads no
    /// tile and each draws its own selection. Reading it observes that tile,
    /// and whether the list leads them.
    func tileLook(of tabID: UUID) -> BrowserSidebarRowLook? {
        let look = look(of: tabID)
        guard let shownElsewhere = tiles.shownElsewhere else { return nil }
        return shownElsewhere.contains(tabID) ? .selected : look
    }

    #if os(macOS)
        /// Where the pinned tile of `tabID` shows the moving selection, or nil
        /// while no such tile is drawn.
        func tileUnderlay(of tabID: UUID) -> BrowserSidebarTileUnderlay.PlatformView? {
            rows[tabID]?.tileUnderlay
        }
    #endif

    private func row(of tabID: UUID) -> Row {
        if let row = rows[tabID] { return row }
        let row = Row()
        rows[tabID] = row
        return row
    }

    // MARK: - Mutators

    /// Has the row of `tabID` draw `look`. One that draws it already is left
    /// alone, however often a scroll asks.
    func show(_ look: BrowserSidebarRowLook, of tabID: UUID) {
        guard askedLook(of: tabID) != look else { return }
        row(of: tabID).look = look
    }

    /// Leads the pinned tiles from now on, but for those `shownElsewhere`,
    /// which stay selected, or lets each draw its own selection for nil.
    func leadTiles(shownElsewhere: Set<UUID>?) {
        tiles.shownElsewhere = shownElsewhere
    }

    #if os(macOS)
        /// The pinned tile of `tabID` shows the moving selection in `underlay`.
        func recordTile(_ underlay: BrowserSidebarTileUnderlay.PlatformView, of tabID: UUID) {
            row(of: tabID).tileUnderlay = underlay
        }
    #endif

    /// The row of `tabID` shows its rename field.
    func beginRenaming(_ tabID: UUID) {
        renamingTabID = tabID
    }

    /// The row of `tabID` no longer shows its rename field. Another row may
    /// have begun a rename before this one's field went, and keeps it.
    func endRenaming(_ tabID: UUID) {
        if renamingTabID == tabID { renamingTabID = nil }
        rowDidEndRenaming?(tabID)
    }

    /// Forgets a rename under way, as the list stops giving its rows the
    /// stage and so would not hear it end.
    func forgetRenaming() {
        renamingTabID = nil
    }

    /// Lets go of the rows of tabs that are gone, once they outnumber the
    /// Space's `tabCount` by enough to be worth looking for.
    func forgetRows(beyond tabCount: Int, keeping holds: (UUID) -> Bool) {
        guard rows.count > tabCount + Self.staleRowAllowance else { return }
        rows = rows.filter { holds($0.key) }
    }
}

extension EnvironmentValues {
    /// The stage a list that moves the selection itself gives its rows, or
    /// nil where each row draws its own selection.
    @Entry var browserSidebarSelectionStage: BrowserSidebarSelectionStage? = nil
}
