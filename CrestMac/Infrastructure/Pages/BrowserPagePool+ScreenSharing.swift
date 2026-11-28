import AppKit

extension BrowserPagePool {
    // MARK: - Variables

    /// A page of this window that asks to share the screen while the window
    /// shows another tab, as a call asks from its floating window. The window
    /// asks for it over whatever it shows; a page on screen asks over itself.
    var offScreenShareRequest: BrowserPage? {
        livePages.first { page in
            guard page.shareSourceOffer != nil, page.windowRouting?.pool === self,
                let tabID = page.navigationContext?.tabID
            else { return false }
            return !presentedTabIDs.contains(tabID)
        }
    }

    // MARK: - Actions - Screen Sharing

    /// The tab at the other end of the tab sharing `page` takes part in: the
    /// tab it shares, or the tab sharing it. Nil when Crest does not know it,
    /// as for a capture the picker did not start.
    func tabSharingCounterpart(of page: BrowserPage) -> UUID? {
        let counterpart = livePages.first { candidate in
            (page.isSharingTab && page.sharedTabPageIDs.contains(candidate.corePage.id))
                || (page.isSharedAsTab && candidate.isSharingTab
                    && candidate.sharedTabPageIDs.contains(page.corePage.id))
        }
        return counterpart?.navigationContext?.tabID
    }

    /// Whether `asking` may offer the page `pageID` to share: one whose tab
    /// the asking page's Space shows, so the Spaces of a group, which share
    /// one profile, never offer each other's tabs. A page that holds no tab is
    /// offered as before.
    func offersToShare(_ pageID: UUID, from asking: BrowserPage) -> Bool {
        guard let held = livePages.first(where: { $0.corePage.id == pageID }),
            let tabID = held.navigationContext?.tabID
        else { return true }
        return browser.spaceModel(asking.spaceID)?.shownTab(tabID) != nil
    }

    /// Where the tab holding the page `pageID` sits in its Space's tabs, and
    /// what the sidebar calls it.
    func shareTabPlacement(ofPage pageID: UUID) -> BrowserShareSourceOffer.TabPlacement? {
        guard let held = livePages.first(where: { $0.corePage.id == pageID }),
            let tabID = held.navigationContext?.tabID,
            let space = browser.spaceModel(held.spaceID),
            let position = space.tabs.models.firstIndex(where: { $0.id == tabID })
        else { return nil }
        return BrowserShareSourceOffer.TabPlacement(position: position, name: space.tabs.models[position].shownTitle)
    }

    /// Brings the window forward for a share request one of its pages makes
    /// while another window or app is in front: the person just asked from
    /// Crest, as from a call's floating window, and the question waits in
    /// this window.
    func revealShareRequest() {
        guard let window = presentationWindow, !(NSApp.isActive && window.isKeyWindow) else { return }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
}
