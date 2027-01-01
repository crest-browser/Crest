import SwiftUI

struct MobileBrowserTransientOverlaySurface: View {
    let model: MobileBrowserTransientOverlayModel
    let presentationPhase: BrowserPeekPresentationPhase
    let spaceAccess: BrowserSpaceAccessController

    var body: some View {
        BrowserTransientOverlayContent(
            space: model.spaceModel,
            browser: model.browser,
            spaceAccess: spaceAccess,
            selectSpace: model.selectLockedSpace
        ) {
            MobileBrowserTransientUnlockedContent(
                model: model,
                presentationPhase: presentationPhase
            )
        }
        .modifier(MobileBrowserTransientLifecycleModifier(model: model))
    }
}
