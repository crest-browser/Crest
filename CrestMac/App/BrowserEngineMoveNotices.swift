import Foundation

/// Offers another engine for protected video the page's own engine cannot
/// play. The page stays, with its sign-in, until the person takes the offer.
@MainActor
final class BrowserEngineMoveNotices {
    // MARK: - Variables

    private weak var core: CrestCore?
    /// The latest offer and the window's notices it shows in.
    private var shown: (notice: BrowserNotice, notices: BrowserNotices)?

    // MARK: - Initializers

    init(core: CrestCore) {
        self.core = core
        core.follow(ProtectedMediaOffered.self, owner: self) { [weak self] in self?.offered($0) }
    }

    // MARK: - Actions - Offers

    /// Names the site, because the page that asked may not be the one on screen.
    private func offered(_ offer: ProtectedMediaOffered) {
        let engine = String(localized: offer.engine.title)
        let message = String(localized: "Protected video on \(offer.origin.host) needs \(engine)")
        let action = BrowserNoticeAction(title: String(localized: "Open in \(engine)")) { [weak self] in
            self?.take(offer)
        }
        let notice = BrowserNotice(message: message, systemImage: "play.rectangle", action: action)
        shown = BrowserNoticeCenter.shared.post(notice, for: offer.windowID).map { (notice, $0) }
    }

    /// Moves the page, and puts the offer away with it.
    private func take(_ offer: ProtectedMediaOffered) {
        if let shown { shown.notices.dismiss(shown.notice) }
        shown = nil
        core?.open(offer.origin, in: offer.spaceID, on: offer.engine, moving: offer.pageID)
    }
}
