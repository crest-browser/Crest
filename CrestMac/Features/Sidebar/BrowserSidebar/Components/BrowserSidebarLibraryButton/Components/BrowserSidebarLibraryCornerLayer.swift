import SwiftUI

/// What the Library button's corner lays over its region: the list of
/// downloads that grows out of it while the pointer rests there
/// (``BrowserSidebarLibraryFlyout``), and above it the pile of new files
/// (``BrowserSidebarLibraryStack``), which moves between the button and the
/// list's rows, with the badge on top.
///
/// The badge counts only the new downloads the pile does not show, as the
/// pile is itself the sign of the files in it, and rings with the progress of
/// downloads on their way. It tucks away under the files as they rise over it
/// into the list, and comes back once they have settled.
struct BrowserSidebarLibraryCornerLayer: View {
    // MARK: - Variables

    let context: BrowserSidebarContext
    /// The Library button's frame in the space the layer is laid out in.
    let corner: CGRect
    /// How the button stands, which the list leaves it by.
    var form = BrowserLayoutPieceForm.row
    /// The size of the space the layer is laid out in.
    let space: CGSize
    /// Whether that space stands against the window's leading edge.
    var standsAtLeadingEdge = true
    let presentation: BrowserSidebarLibraryFlyoutPresentation

    // MARK: - Actions - Drawing

    var body: some View {
        let downloads = BrowserSidebarLibraryCorner(context: context)
        ZStack {
            if presentation.isShown {
                BrowserSidebarLibraryFlyout(
                    browser: context.browser, downloads: downloads, corner: corner, form: form, space: space,
                    standsAtLeadingEdge: standsAtLeadingEdge, presentation: presentation,
                    openLibrary: {
                        presentation.dismiss()
                        context.utilityPresentation.present(.library)
                    }
                )
                // It comes in around the files rising into it, and fades as
                // they settle back onto the pile.
                .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
        }
        .frame(width: space.width, height: space.height)
        .overlayPreferenceValue(BrowserSidebarLibraryFlyout.RowAnchors.self) { anchors in
            let isCovered = presentation.isShown && !downloads.stacked.isEmpty
            GeometryReader { proxy in
                ZStack {
                    BrowserSidebarLibraryStack(
                        files: downloads.stacked, corner: corner, space: space,
                        rows: presentation.isShown ? anchors.mapValues { proxy[$0] } : [:],
                        isRaised: presentation.isOnButton, pressedID: presentation.pressedID,
                        carriedID: presentation.carriedID
                    )
                    .zIndex(1)
                    badge(for: downloads)
                        // The list covers it where it lies over the button.
                        .opacity(isCovered ? 0 : 1)
                        .animation(isCovered ? CrestMotion.dismissal : badgeReturn, value: isCovered)
                        .zIndex(isCovered ? 0 : 2)
                }
            }
            .allowsHitTesting(false)
        }
    }

    /// The badge's return once the files have settled back onto the pile.
    private var badgeReturn: Animation {
        CrestMotion.utilityFanReveal.delay(CrestMotion.utilityFanRevealTransition / 2)
    }

    /// The count of new downloads the pile does not show, at the button's
    /// corner, ringed while downloads run. A locked Space shows no pile, so
    /// its badge counts them all.
    @ViewBuilder
    private func badge(for offered: BrowserSidebarLibraryCorner) -> some View {
        let space = context.browser.shownSpace
        let downloadCenter = context.pageAccess.downloadCenter
        let state = space.flatMap { downloadCenter.badge(for: $0.profileID) }
        let newCount = state.map(offered.unpiledCount) ?? 0
        let downloads = space.map { downloadCenter.items(for: $0.profileID) } ?? []
        let isTransferring = downloads.contains { $0.phase.isTransferring }
        if newCount > 0 || isTransferring {
            Color.clear
                .frame(width: corner.width, height: corner.height)
                .overlay(alignment: .topTrailing) {
                    BrowserUtilityNotificationBadge(
                        count: newCount,
                        tint: downloads.badgeTint(
                            otherwise: space?.settings.look.primaryColor.color ?? CrestBrandTheme.accent),
                        progress: downloads.notificationProgress, isTransferring: isTransferring
                    )
                    .animation(CrestMotion.contentState, value: isTransferring)
                    .offset(
                        x: BrowserUtilitySwitcherLayout.notificationBadgeOffset,
                        y: -BrowserUtilitySwitcherLayout.notificationBadgeOffset
                    )
                }
                .position(x: corner.midX, y: corner.midY)
        }
    }
}
