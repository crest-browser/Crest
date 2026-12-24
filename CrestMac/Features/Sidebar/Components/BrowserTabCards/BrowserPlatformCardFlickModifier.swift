import SwiftUI

/// On the Mac a card closes by its X, so nothing here answers a flick.
struct BrowserPlatformCardFlickModifier: ViewModifier {
    let isEnabled: Bool
    let mayBegin: () -> Bool
    let changed: (BrowserTabCardFlick.Phase) -> Void

    func body(content: Content) -> some View {
        content
    }
}
