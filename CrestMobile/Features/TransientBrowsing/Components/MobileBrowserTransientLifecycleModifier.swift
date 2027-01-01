import SwiftUI

struct MobileBrowserTransientLifecycleModifier: ViewModifier {
    let model: MobileBrowserTransientOverlayModel

    /// Whether the card's Space is locked, which takes its page back.
    private var isLocked: Bool { model.spaceModel?.isLocked == true }

    func body(content: Content) -> some View {
        content
            .onChange(of: isLocked, initial: true) { _, isLocked in
                if isLocked { model.window.unload() }
            }
            .onDisappear(perform: model.window.disappeared)
    }
}
