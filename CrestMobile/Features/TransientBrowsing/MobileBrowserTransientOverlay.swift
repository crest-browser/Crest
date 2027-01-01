import SwiftUI

struct MobileBrowserTransientOverlay: View {
    let presentationPhase: BrowserPeekPresentationPhase
    let spaceAccess: BrowserSpaceAccessController
    @State private var model: MobileBrowserTransientOverlayModel

    init(
        request: any MobileBrowserTransientRequest,
        window: BrowserTransientWindow,
        presentationPhase: BrowserPeekPresentationPhase,
        browser: BrowserStore,
        pages: MobileBrowserPageStore,
        coordinator: BrowserTransientBrowsingCoordinator,
        spaceAccess: BrowserSpaceAccessController,
        didPromote: @escaping () -> Void = {}
    ) {
        self.presentationPhase = presentationPhase
        self.spaceAccess = spaceAccess
        _model = State(
            initialValue: MobileBrowserTransientOverlayModel(
                request: request,
                window: window,
                browser: browser,
                pages: pages,
                coordinator: coordinator,
                didPromote: didPromote
            )
        )
    }

    var body: some View {
        MobileBrowserTransientOverlaySurface(
            model: model,
            presentationPhase: presentationPhase,
            spaceAccess: spaceAccess
        )
    }
}
