import SwiftUI

struct BrowserRootPeekLayer: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let transientBrowsing: BrowserTransientBrowsingCoordinator
    let space: SpaceModel
    /// Whether the pages meet a docked sidebar, which leaves no frame on that
    /// edge.
    let docked: Bool
    @Environment(\.layoutDirection) private var layoutDirection

    // MARK: - Actions - Drawing

    @ViewBuilder
    var body: some View {
        ForEach(
            transientBrowsing.peekRequests.filter {
                $0.assignment == BrowserSpaceRuntimeAssignment(space: space)
                    && $0.sourceTabID == model.browser.selectedTabID(in: space.id)
            }
        ) { request in
            BrowserPeekOverlay(
                request: request,
                browser: model.browser,
                pages: model.pages,
                coordinator: transientBrowsing,
                reservedLeadingWidth: 0,
                layoutDirection: layoutDirection,
                spaceAccess: model.spaceAccess,
                frameInsets: BrowserChromeAppearance.device(windowCornerRadius: nil)
                    .pageInsets(docked: docked, direction: layoutDirection),
                shownSidebarRowFrame: shownSidebarRowFrame
            )
            .environment(
                \.browserWebFocusRestorationGate,
                BrowserWebFocusRestorationGate(
                    browserChromeOwnsFocus: !request.isSelected(in: model.browser), pageChromeOwnsFocus: false)
            )
            // The card keeps Split View from handing the pointer to the card
            // beneath it.
            .environment(\.browserTransientCardFrameReport) { [chrome = model.splitCoveringChrome] frame in
                chrome.record(request, frame: frame)
            }
            .onDisappear { model.splitCoveringChrome.record(request, frame: nil) }
            .zIndex(BrowserRootMetrics.peekZIndex)
        }
    }

    // MARK: - Actions - Background Tab Landing

    private func shownSidebarRowFrame(ofTab tabID: UUID, in assignment: BrowserSpaceRuntimeAssignment) -> CGRect? {
        guard model.sidebarPresentation.showsSidebar, assignment == BrowserSpaceRuntimeAssignment(space: space)
        else { return nil }
        return model.sidebarInteraction.sidebarReorderState.frame(ofRow: .tab(tabID), in: assignment)
    }
}
