import Foundation

/// The shown Space's downloads as the Library button's corner offers them:
/// the new files it piles up, newest first, and the downloads its list shows,
/// the piled files first, as the core picks them. A locked Space offers none.
///
/// Opening a file from the corner, or handing it on to a folder, a page or an
/// app, marks that file alone as seen, so the next new file comes to the top
/// of the pile.
@MainActor
struct BrowserSidebarLibraryCorner {
    // MARK: - Variables

    /// The finished files nobody has looked at, newest first.
    let stacked: [DownloadState]
    /// The downloads the button's list shows, nearest the button first: the
    /// piled files, then the newest others, whatever their phase.
    let listed: [DownloadState]

    private let downloadCenter: BrowserDownloadCenter
    private let actions: BrowserUtilityListActions
    private let assignment: BrowserSpaceRuntimeAssignment?

    // MARK: - Initializers

    init(context: BrowserSidebarContext) {
        let downloadCenter = context.pageAccess.downloadCenter
        self.downloadCenter = downloadCenter
        actions = context.utilityActions
        guard let space = context.browser.shownSpace, !context.spaceAccess.isLocked(space),
            let badge = downloadCenter.badge(for: space.profileID)
        else {
            stacked = []
            listed = []
            assignment = nil
            return
        }
        assignment = BrowserSpaceRuntimeAssignment(space: space)
        stacked = badge.stackedIDs.compactMap(downloadCenter.item)
        listed = badge.listedIDs.compactMap(downloadCenter.item)
    }

    // MARK: - Actions - Files

    /// Opens the file in the app the system gives it, and marks it seen.
    func openFile(_ file: DownloadState) {
        guard let assignment else { return }
        actions.performDownloadAction(.open(file.id, .open), assignment)
        acknowledge(file)
    }

    /// Marks the file seen, as it was handed on.
    func acknowledge(_ file: DownloadState) {
        downloadCenter.acknowledge(file.id)
    }

    /// What the hand does with `file` in the corner whose list `presentation`
    /// shows: a click opens it, and a file handed on is marked seen and hides
    /// the list.
    func hand(
        for file: DownloadState, presentation: BrowserSidebarLibraryFlyoutPresentation
    ) -> BrowserDownloadFilePickUp.Hand {
        BrowserDownloadFilePickUp.Hand(
            press: { presentation.press(file.id, isDown: $0) },
            open: {
                presentation.dismiss()
                openFile(file)
            },
            lift: { presentation.lift(file.id) },
            put: { isHandedOn in
                if isHandedOn { acknowledge(file) }
                presentation.put(file.id, isHandedOn: isHandedOn)
            })
    }
}
