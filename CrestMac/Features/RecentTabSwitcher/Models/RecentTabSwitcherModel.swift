import CoreGraphics
import Observation

/// What the recent tabs panel draws, and how the pointer reaches the hold the
/// core keeps: the tabs it holds, the pictures and the store that names each.
@MainActor
@Observable
final class RecentTabSwitcherModel {
    // MARK: - Variables

    /// The window's held recent tabs, as the core said them last.
    var held: HeldRecentTabs
    let browser: BrowserStore
    let snapshots: BrowserTabPictures

    /// Where each card sits in the panel's own coordinates, top left origin.
    @ObservationIgnored var cardFrames: [Int: CGRect] = [:]
    /// Where the panel sits in the window's content, top left origin, which
    /// tells a click on it from a click elsewhere in the window.
    @ObservationIgnored var panelFrame: CGRect = .null
    /// Where the pointer was when the panel first saw it. The panel follows
    /// the pointer only once it moves from there, so a pointer resting where
    /// the panel appears leaves the keyboard's highlight alone.
    @ObservationIgnored private var restingPointer: CGPoint?
    @ObservationIgnored private var hasPointerMoved = false

    // MARK: - Initializers

    init(held: HeldRecentTabs, browser: BrowserStore, snapshots: BrowserTabPictures) {
        self.held = held
        self.browser = browser
        self.snapshots = snapshots
    }

    // MARK: - Actions - Pointer

    /// Highlights the card under `point`, in the panel's coordinates, once the
    /// pointer has moved since the panel appeared.
    func pointerMoved(to point: CGPoint) {
        guard let resting = restingPointer else {
            restingPointer = point
            return
        }
        if !hasPointerMoved { hasPointerMoved = hypot(point.x - resting.x, point.y - resting.y) > 1 }
        guard hasPointerMoved, let index = cardFrames.first(where: { $0.value.contains(point) })?.key else { return }
        guard index != held.highlighted else { return }
        highlight(index, chooses: false)
    }

    /// Shows the item at `index`, as a click on its card does.
    func choose(_ index: Int) {
        highlight(index, chooses: true)
    }

    private func highlight(_ index: Int, chooses: Bool) {
        _ = try? browser.core.send(
            HighlightHeldRecentTab(windowID: browser.windowID, index: index, chooses: chooses))
    }

    // MARK: - Actions - Reading

    /// The tabs of `item` as its Space holds them, in display order.
    func tabs(of item: RecentTabItem) -> [TabStateModel] {
        guard let space = space(of: item) else { return [] }
        return item.tabIDs.compactMap { space.shownTab($0) }
    }

    /// The Space `item` belongs to.
    func space(of item: RecentTabItem) -> SpaceModel? {
        browser.spaceModel(item.spaceID)
    }

    /// Whether the items come from more than one Space, as the Spaces of a
    /// Sub-Space group's do, so each card names its Space.
    var mixesSpaces: Bool {
        Set(held.items.map(\.spaceID)).count > 1
    }

    /// What VoiceOver says for the item at `index`: its titles, and its
    /// Space's name when the items come from more than one.
    func spokenTitle(at index: Int) -> String {
        guard held.items.indices.contains(index) else { return "" }
        let item = held.items[index]
        let title = tabs(of: item).map(\.shownTitle).joined(separator: ", ")
        if mixesSpaces, let space = space(of: item) {
            return String(localized: "\(title), \(space.settings.name), \(index + 1) of \(held.items.count)")
        }
        return String(localized: "\(title), \(index + 1) of \(held.items.count)")
    }
}
