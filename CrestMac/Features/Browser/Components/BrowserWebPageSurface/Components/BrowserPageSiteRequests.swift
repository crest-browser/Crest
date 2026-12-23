import SwiftUI

extension EnvironmentValues {
    /// Whether the window's layout has neither an address field nor Site
    /// Controls for its pages' prompts to ask from, so each page asks for
    /// itself.
    @Entry var pagesAskForThemselves = false
}

/// What a page shows for its site in a window whose layout has neither an
/// address field nor Site Controls: the site's requests, as a card in the
/// page's top trailing corner, and the page's Site Controls, which open from
/// that corner when a command asks for them.
struct BrowserPageSiteRequests: View {
    // MARK: - Variables

    let page: BrowserPage
    let browser: BrowserStore
    let isPageActive: Bool
    /// Hears how far down the corner the card reaches, zero without one.
    let depthChanged: (CGFloat) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.browserPagePresentation) private var presentation

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: 0) {
            if let request = page.sitePermissionRequests.current {
                BrowserPagePermissionCard(request: request, page: page)
                    .padding(.bottom, CrestSpacing.small)
                    .id(request.id)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .onGeometryChange(for: CGFloat.self) {
            $0.size.height
        } action: {
            depthChanged($0)
        }
        .onDisappear { depthChanged(0) }
        .padding(.top, BrowserRootMetrics.noticeInset)
        .padding(.horizontal, BrowserRootMetrics.noticeInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .animation(motion, value: page.sitePermissionRequests.current?.id)
        .background(alignment: .topTrailing) { siteControls }
        // A page kept ready in another Space asks nobody.
        .pagePermissionHost(presentation == .hidden ? nil : page.sitePermissionRequests)
    }

    /// The page's Site Controls, unseen, for what a command opens on them and
    /// for an extension's popup with no pinned button to open from.
    @ViewBuilder private var siteControls: some View {
        if isPageActive, presentation == .presented, page.live.displayURL != nil,
            let space = browser.spaceModel(page.spaceID)
        {
            BrowserSiteControlButton(
                configuration: BrowserSiteControlConfiguration(
                    page: page, space: space, selectedTabID: browser.core.state.pages[page.corePage.id]?.tabID,
                    presentationChanged: { _ in }, contextMenuPresentationChanged: { _ in }, presentsRequests: false)
            )
            .opacity(0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .padding(.trailing, BrowserRootMetrics.noticeInset)
        }
    }

    /// A request arriving presents; the last one answered dismisses.
    private var motion: Animation? {
        (page.sitePermissionRequests.current == nil ? CrestMotion.dismissal : CrestMotion.feedbackPresentation)
            .unlessReducingMotion(reduceMotion)
    }
}
