import Foundation

extension BrowserSidebarPageAccess {
    /// Binds the sidebar's page seam to the window's card pool, which also
    /// answers for a tab's sharing, the switch a running share offers and the
    /// audio a row draws.
    init(pages: BrowserPagePool, browser: BrowserStore, spaceAccess: BrowserSpaceAccessController) {
        self.init(
            pages: pages, browser: browser, spaceAccess: spaceAccess,
            selectPages: { pages.selectSpace(accessController: spaceAccess) })
        isSharedAsTab = { assignment in
            pages.residentPage(matching: assignment)?.isSharedAsTab ?? false
        }
        isSharingTab = { assignment in
            pages.residentPage(matching: assignment)?.isSharingTab ?? false
        }
        stopTabSharing = { assignment in
            pages.residentPage(matching: assignment)?.stopTabSharing()
        }
        tabSharingCounterpartID = { assignment in
            pages.residentPage(matching: assignment).flatMap(pages.tabSharingCounterpart(of:))
        }
        switchSharedTab = { assignment, offer, destinationPageID in
            guard let capturingPageID = offer.capturingPageID, let sessionID = offer.sessionID else { return }
            do {
                try browser.core.send(
                    SwitchSharedTab(
                        capturingPageID: capturingPageID,
                        sessionID: sessionID,
                        revision: offer.revision,
                        destinationPageID: destinationPageID,
                        windowID: browser.windowID
                    ))
            } catch {
                // A refused request is a race, not something the person must
                // answer: the offer recomputes and the control is simply gone.
                DiagnosticLog.pages.notice(
                    "Tab \(assignment.tabID) could not share instead: \(DiagnosticLog.describe(error))")
            }
        }
        audioSpectrum = { assignment in
            pages.audioSpectrum(matching: assignment)
        }
    }
}
