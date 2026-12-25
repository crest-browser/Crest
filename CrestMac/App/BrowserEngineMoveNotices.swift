import Foundation

/// Offers another engine for protected video the page's own engine cannot
/// play. The page stays, with its sign-in, until the person takes the offer.
@MainActor
final class BrowserEngineMoveNotices {
    // MARK: - Types

    /// An offer's notice, and the window's notices it shows in.
    private struct Posted {
        let notice: BrowserNotice
        weak var notices: BrowserNotices?
    }

    // MARK: - Variables

    private weak var core: CrestCore?
    /// The latest offer made for each window.
    private var shown: [UUID: Posted] = [:]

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
        let notices = BrowserNoticeCenter.shared.post(notice, for: offer.windowID)
        shown[offer.windowID] = Posted(notice: notice, notices: notices)
    }

    /// Moves the page, and puts the offer away with it.
    private func take(_ offer: ProtectedMediaOffered) {
        if let posted = shown.removeValue(forKey: offer.windowID) { posted.notices?.dismiss(posted.notice) }
        core?.open(offer.origin, in: offer.spaceID, on: offer.engine, moving: offer.pageID)
    }
}
