import Foundation

/// What an import brings beside its Spaces: the passwords read for it, and
/// how many more it asked for that couldn't be read.
struct BrowserOnboardingPreparedImport {
    let passwords: [BrowserImportedPassword]
    var unreadPasswordCount = 0
}

extension SetupFailure {
    /// What the person is told of the failure: the words the Mac gave it, or
    /// Crest's own for a browser that went or a folder without its data.
    var message: String {
        if let detail { return detail }
        guard reason == .dataFolder, let source else {
            return String(
                localized: "That browser is no longer available on this Mac.",
                comment: "Browser-import error shown when a selected source app disappears.")
        }
        return String(
            localized:
                "Crest could not read \(source.title) data there. Try Allow Access again, or choose the \(source.title) data folder if it moved.",
            comment: "Browser-import error. Both variables are the source browser name.")
    }
}
