import SwiftUI

/// Chooses what a transient overlay shows: the page, or the lock that stands
/// in front of it.
///
/// A Peek or Quick Window borrows a Space, which can lock while the overlay is
/// open, and the core closes it when the Space goes. Both shells answer that
/// the same way, so the choice is made once here and each shell supplies only
/// its own unlocked content.
struct BrowserTransientOverlayContent<UnlockedContent: View>: View {
    let space: SpaceModel?
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController
    let selectSpace: (BrowserSpaceRuntimeAssignment) -> Void
    let unlockedContent: UnlockedContent

    init(
        space: SpaceModel?,
        browser: BrowserStore,
        spaceAccess: BrowserSpaceAccessController,
        selectSpace: @escaping (BrowserSpaceRuntimeAssignment) -> Void,
        @ViewBuilder unlockedContent: () -> UnlockedContent
    ) {
        self.space = space
        self.browser = browser
        self.spaceAccess = spaceAccess
        self.selectSpace = selectSpace
        self.unlockedContent = unlockedContent()
    }

    var body: some View {
        if let space {
            if spaceAccess.isLocked(space) {
                BrowserSpaceAccessView(
                    space: space,
                    accessController: spaceAccess,
                    otherSpaces: BrowserTransientSpaceMenuRows(browser: browser, select: selectSpace)
                )
            } else {
                unlockedContent
            }
        }
    }
}
