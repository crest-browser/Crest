import SwiftUI

struct BrowserPopupWindowView: View {
    // MARK: - Variables

    let model: BrowserPopupWindowModel

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if let page = model.page, let space = model.space {
                VStack(spacing: 0) {
                    BrowserPopupAddressBar(model: model)
                    Divider()
                    BrowserWebContentView(
                        page: page, browser: model.browser, pages: model.pages, isInSinglePageWindow: true
                    )
                    .environment(\.spaceChromeAccent, space.settings.paint.primary.color)
                }
            }
        }
        .onChange(of: model.title, initial: true) { _, title in model.window?.title = title }
        .onChange(of: model.page == nil || model.space == nil, initial: true) { _, unavailable in
            if unavailable { model.window?.closeAfterApproval() }
        }
        .onChange(of: scenePhase) { _, phase in
            model.lease.setActive(phase == .active)
            if phase == .inactive { model.spaceAccess.lockAllForInactiveScene() }
            if phase == .background { model.spaceAccess.lockAll() }
        }
    }
}
