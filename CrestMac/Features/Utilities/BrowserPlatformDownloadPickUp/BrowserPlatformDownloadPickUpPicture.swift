import SwiftUI

/// The picture of a download that ``BrowserPlatformDownloadPickUp`` lifts:
/// where it lies, and its place left empty while it travels.
struct BrowserPlatformDownloadPickUpPicture: ViewModifier {
    // MARK: - Variables

    @Environment(\.browserDownloadPictureIsCarried) private var isCarried

    // MARK: - Actions - Rendering

    func body(content: Content) -> some View {
        content
            .opacity(isCarried ? 0 : 1)
            .anchorPreference(key: BrowserDownloadFilePickUp.PictureAnchor.self, value: .bounds) { $0 }
    }
}
