import Foundation

/// What the page says for a moment over itself once a capture or a copy of
/// its address ended.
struct BrowserDeveloperCaptureFeedback: Sendable {
    // MARK: - Static Variables

    static let urlCopied = Self(message: ToastNotice.copiedURL.text)
    static let captureCopied = Self(message: "Capture Copied")
    static let captureFailed = Self(message: "Couldn’t Capture Page")
    static let fullPageCopied = Self(message: "Full Page Capture Copied")
    static let fullPageFailed = Self(message: "Couldn’t Capture Full Page")
    static let portraitSaved = Self(message: "Portrait Capture Saved")
    static let portraitFailed = Self(message: "Couldn’t Save Portrait Capture")

    // MARK: - Variables

    let message: LocalizedStringResource
}
