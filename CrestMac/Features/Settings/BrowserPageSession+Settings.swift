import Foundation

extension BrowserPageSession where Self: AnyObject {
    /// The native prompt is tied to the page and the exact edit it proposed.
    /// A changed or withdrawn prompt cannot authorize the edit.
    func resolve<Request: Query>(
        _ request: Request, confirm: (BrowserSettingsConfirmation) -> Void,
        apply: @escaping (Self, any Intent) throws -> Data
    ) throws -> Data where Request.Answer == SettingsPageEditAnswer {
        switch try core.query(request).change {
        case .settingsImmediateCommit(let change):
            return try apply(self, change.intent)
        case .settingsConfirmedCommit(let asked):
            confirm(
                BrowserSettingsConfirmation(change: asked) { [weak self] in
                    guard let self, case .settingsConfirmedCommit(let change) = try? core.query(request).change,
                        asked.title == change.title, asked.message == change.message,
                        asked.confirmTitle == change.confirmTitle, asked.isDestructive == change.isDestructive
                    else { return }
                    _ = try? apply(self, change.intent)
                })
            return Data()
        default: throw WireError.malformed("Unavailable settings edit")
        }
    }
}
