import Foundation

// MARK: - Clear Undo

extension MobileBrowserRootModel: BrowserTabsClearUndoing {
    /// Offers to take back `clearing` from the notice that reports it, for as
    /// long as that notice shows. Nothing here does it again.
    func offerUndo(of clearing: BrowserTabsClearing) {
        let notice = BrowserNotice.archived(clearing) { [weak self] in self?.takeBack(clearing) }
        offeredUndo = (clearing.id, notice)
        pages.notices.show(notice)
    }

    /// Takes `clearing` back once, however often its notice is tapped as it
    /// leaves: the core opens the tabs again where they stood, the window's
    /// pages follow the session and the notice goes. Refused, a notice says
    /// why in its place.
    private func takeBack(_ clearing: BrowserTabsClearing) {
        guard let offered = offeredUndo, offered.clearingID == clearing.id else { return }
        offeredUndo = nil
        do {
            try browser.restoreClearedTabs(clearing)
            pages.notices.dismiss(offered.notice)
        } catch {
            let reason = error.message ?? ClearedTabsGone(clearID: clearing.id).message
            pages.notices.show(.failure(String(localized: reason)))
        }
    }
}
