import SwiftUI

/// Routes engine-created pages to the shell that owns their opener.
struct BrowserPopupWindowPresentation: ViewModifier {
    let pages: BrowserPagePool

    @Environment(\.browserMacWindows) private var windows

    func body(content: Content) -> some View {
        content.onAppear { windows?.installPopupPresenters(in: pages) }
    }
}
