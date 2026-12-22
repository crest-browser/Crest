import SwiftUI

/// The Close button at a tab chip's end, `size` across.
struct BrowserLayoutChipClose: View {
    // MARK: - Variables

    let size: CGFloat
    let close: () -> Void

    // MARK: - Actions - Presentation

    var body: some View {
        Button(String(localized: "Close Tab"), systemImage: "xmark", action: close)
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle(controlSize: CGSize(width: size, height: size)))
            .font(.system(size: size / 2, weight: .bold))
    }
}
