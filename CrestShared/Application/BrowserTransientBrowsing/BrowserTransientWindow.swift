import Foundation
import Observation

/// One Quick Window or Peek this device shows: the live page it holds, and
/// what the person does with it, the same way on the Mac, iPhone and iPad.
///
/// The core decides when it closes, what goes to the archive, how it becomes a
/// tab and which Space a site remembers. This tells the core what happened,
/// and holds the page until what shows it has left the screen.
@Observable
@MainActor
final class BrowserTransientWindow {
    // MARK: - Types

    /// Opens a page at an address in a Space, or answers nil when it can't.
    typealias MakeLease = @MainActor (URL, SpaceModel) -> BrowserPlatformTransientPageLease?

    /// Moves a lease's live page into a tab of a Space, answering whether it did.
    typealias AdoptPage = @MainActor (BrowserPlatformTransientPageLease, UUID, SpaceModel) -> Bool

    /// What keeping the page left: the new tab, or none when there was no
    /// address to keep, and whether the live page moved into it.
    struct KeptPage {
        let tabID: UUID?
        let movedLivePage: Bool
    }

    // MARK: - Static Variables

    /// The least time, in seconds, between two uses the core hears of while
    /// the person types or scrolls.
    private static let useInterval: TimeInterval = 15

    // MARK: - Variables

    let id: UUID
    let browser: BrowserStore
    /// The Space it browses.
    private(set) var assignment: BrowserSpaceRuntimeAssignment
    private(set) var lease: BrowserPlatformTransientPageLease?
    /// Why it closed, or nil while it is open.
    private(set) var closing: TransientWindowClosing?
    /// The title its page had when a locked Space took the page back.
    private(set) var storedTitle: String?

    /// Hears that the core closed it, apart from a page the person kept, which
    /// whoever kept it finishes.
    @ObservationIgnored var didClose: (() -> Void)?

    /// Where it is while it has no page: what it opens, or showed last.
    private var storedURL: URL?
    /// The page a locked Space took back, unloaded with its state kept, so the
    /// core still knows what it showed until another page takes its place.
    @ObservationIgnored private var unloadedPage: CorePage?
    @ObservationIgnored private let isQuickWindow: Bool
    /// Whether something on screen draws the page now.
    @ObservationIgnored private var isOnScreen = false
    @ObservationIgnored private var reportedUseAt = Date()

    var isOpen: Bool { closing == nil }

    /// Whether the person kept its page as a tab.
    var isKept: Bool { closing == .kept }

    /// The Space it browses, as the read model holds it.
    var space: SpaceModel? { browser.spaceModel(matching: assignment) }

    var page: BrowserPlatformPage? { lease?.page }

    /// Where it is, or nil for an empty Quick Window.
    var url: URL? { lease?.recoverableURL ?? storedURL }

    /// The Space, while it is open and its page may show.
    private var usableSpace: SpaceModel? {
        guard isOpen, let space, !space.isLocked else { return nil }
        return space
    }

    // MARK: - Initializers

    /// Opens one in the core over `browser`'s window, or the window `windowID`
    /// names, at `url`. A Peek names the tab it covers, and a popup window the
    /// page the core already opened for it. Nil when the core refuses it, as
    /// in a locked Space.
    init?(
        id: UUID, showing url: URL?, in assignment: BrowserSpaceRuntimeAssignment,
        presentation: TransientPresentation, browser: BrowserStore, windowID: UUID?, over sourceTabID: UUID? = nil,
        openedPageID: UUID? = nil
    ) {
        self.id = id
        self.browser = browser
        self.assignment = assignment
        storedURL = url
        isQuickWindow = presentation == .quickWindow
        let window = TransientWindowState(
            id: id, workspaceID: browser.family.workspaceID, spaceID: assignment.spaceID, presentation: presentation,
            windowID: windowID, sourceTabID: sourceTabID, address: url?.absoluteString, pageID: openedPageID)
        guard (try? browser.core.send(OpenTransientWindow(window: window))) != nil else { return nil }
        browser.core.follow(TransientWindowClosed.self, owner: self) { [weak self] in self?.closed($0) }
    }

    // MARK: - Actions - Page

    /// Shows its page, which `makeLease` opens where it is unless it has one
    /// that still serves. False when there is nothing to show or its Space
    /// can't show it now.
    @discardableResult
    func show(isActive: Bool, makeLease: MakeLease) -> Bool {
        guard let space = usableSpace else {
            unload()
            return false
        }
        isOnScreen = true
        if let lease, lease.isReusable(for: assignment) {
            lease.setActive(isActive)
            return true
        }
        guard let url else { return false }
        return open(url, in: space, isActive: isActive, makeLease: makeLease)
    }

    /// Goes to `url`: `navigate` takes the page it has there, and `makeLease`
    /// opens one when it has none. Answers whether it did.
    func open(
        _ url: URL, isActive: Bool, navigate: (BrowserPlatformPage) -> Bool, makeLease: MakeLease
    ) -> Bool {
        guard let space = usableSpace else { return false }
        use()
        if let page { return navigate(page) }
        return open(url, in: space, isActive: isActive, makeLease: makeLease)
    }

    private func open(_ url: URL, in space: SpaceModel, isActive: Bool, makeLease: MakeLease) -> Bool {
        lease?.release()
        lease = makeLease(url, space)
        guard let lease else { return false }
        storedURL = url
        forgetUnloadedPage()
        report(lease)
        lease.setActive(isActive)
        return true
    }

    /// Brings back a page memory pressure took.
    func restorePage() {
        guard usableSpace != nil else {
            unload()
            return
        }
        use()
        guard let lease, lease.page == nil else { return }
        lease.restore()
        report(lease)
    }

    /// Whether its page is the one in use, which counts as using it.
    func setActive(_ isActive: Bool) {
        guard usableSpace != nil else {
            unload()
            return
        }
        lease?.setActive(isActive)
        if isActive { use() }
    }

    /// Lets the page go while its Space is locked, keeping what it showed.
    func unload() {
        guard let lease else { return }
        storedURL = lease.recoverableURL
        storedTitle = lease.page?.live.title
        unloadedPage?.release(keepingState: false)
        unloadedPage = lease.unload()
        self.lease = nil
    }

    /// Tells the core which page shows here now.
    private func report(_ lease: BrowserPlatformTransientPageLease) {
        send(ShowTransientPage(id: id, pageID: lease.pageID))
    }

    // MARK: - Actions - Activity

    /// The person used it, which starts its wait to archive itself again.
    func use() {
        guard isQuickWindow, isOpen else { return }
        reportedUseAt = Date()
        send(UseTransientWindow(id: id, held: false))
    }

    /// The person typed, scrolled or moved in it, which happens far more often
    /// than the core needs to hear.
    func useWhileActive() {
        if Date().timeIntervalSince(reportedUseAt) >= Self.useInterval { use() }
    }

    // MARK: - Actions - Spaces

    /// Moves it to the Space `destination` names, where `show` opens its page
    /// again. Answers whether the core allowed it.
    @discardableResult
    func move(to destination: BrowserSpaceRuntimeAssignment) -> Bool {
        let url = url
        guard isOpen, destination != assignment, browser.spaceModel(matching: destination) != nil,
            send(MoveTransientWindow(id: id, spaceID: destination.spaceID))
        else { return false }
        releasePage()
        storedURL = url
        assignment = destination
        return true
    }

    // MARK: - Actions - Keeping and Closing

    /// Keeps the page as a tab of the Space `destination` names, which the
    /// window of `browser` shows when `shows`. `adoptPage` moves the live page
    /// into the tab where the core allows it, and the tab loads it anew
    /// otherwise. Nil, changing nothing, when the core refused it.
    func keep(
        in destination: BrowserSpaceRuntimeAssignment, of browser: BrowserStore, shows: Bool, adoptPage: AdoptPage
    ) -> KeptPage? {
        guard isOpen, browser.spaceModel(matching: destination) != nil,
            let changes = browser.family.perform(
                KeepTransientWindow(
                    id: id, windowID: browser.windowID, spaceID: destination.spaceID, shows: shows),
                from: browser)?.changes
        else { return nil }
        let promoted = changes.compactMap(\.transientPagePromoted).first
        var movedLivePage = false
        if let promoted, promoted.adoptsPage, let lease, let space = browser.spaceModel(matching: destination) {
            movedLivePage = adoptPage(lease, promoted.tabID, space)
        }
        if !movedLivePage { releasePage() }
        return KeptPage(tabID: promoted?.tabID, movedLivePage: movedLivePage)
    }

    /// Closes it, leaving a Quick Window's page in the archive. Closing it
    /// again does nothing.
    func close() {
        guard isOpen else { return }
        send(CloseTransientWindow(id: id))
    }

    /// What showed it left the screen. Its page stays while it is open, as for
    /// a Peek over a tab the person left, and goes once it closed.
    func disappeared() {
        isOnScreen = false
        if isOpen { lease?.setActive(false) } else { releasePage() }
    }

    private func closed(_ change: TransientWindowClosed) {
        guard change.id == id, isOpen else { return }
        closing = change.reason
        guard !isKept else { return }
        if !isOnScreen { releasePage() }
        didClose?()
    }

    // MARK: - Actions - Release

    private func releasePage() {
        lease?.release()
        lease = nil
        forgetUnloadedPage()
    }

    /// Releases the page a locked Space took back for good, so the core
    /// forgets what it showed too.
    private func forgetUnloadedPage() {
        storedTitle = nil
        unloadedPage?.release(keepingState: false)
        unloadedPage = nil
    }

    /// Sends `intent`, answering whether the core allowed it.
    @discardableResult
    private func send(_ intent: some Intent) -> Bool {
        (try? browser.core.send(intent)) != nil
    }
}
