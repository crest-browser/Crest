import SwiftUI

struct BrowserQuickWindowActivityLifecycleModifier: ViewModifier {
    let model: BrowserQuickWindowModel
    let spaceAccess: BrowserSpaceAccessController

    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task(id: model.assignment) {
                model.preparePage(isActive: scenePhase == .active)
            }
            .onChange(of: scenePhase) { _, phase in
                model.window.setActive(phase == .active)
                guard phase != .active else { return }
                if phase == .inactive {
                    spaceAccess.lockAllForInactiveScene()
                } else {
                    spaceAccess.lockAll()
                }
            }
    }
}
