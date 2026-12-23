import SwiftUI

/// Gives a window's controls the keys the menu bar binds, which they show
/// only while a hardware keyboard is attached.
struct MobileCommandKeys: ViewModifier {
    let shortcuts: BrowserShortcutStore

    func body(content: Content) -> some View {
        content
            .environment(\.browserShortcuts, shortcuts)
            .environment(\.commandKeysActHere, MobileHardwareKeyboard.shared.isAttached)
    }
}
