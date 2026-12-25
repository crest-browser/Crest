import SwiftUI

/// The count of new downloads on a Space control: Crest's own badge beside the
/// glyph in the capsule, ringed while downloads run and showing a download's
/// arrow once they have all been seen, as the Mac's Library button does; or
/// the system's count where the control is a toolbar item, since the bar
/// draws its items' content in its own vibrant style and clips anything
/// outside them.
struct MobileSpaceUtilityBadge: ViewModifier {
    let count: Int
    let tint: Color
    let progress: Double?
    /// Whether downloads are running, which keeps the badge up with nothing
    /// new to count.
    let isTransferring: Bool

    @Environment(\.mobileBrowserControlPlacement) private var controlPlacement

    func body(content: Content) -> some View {
        if controlPlacement.movesControlsToToolbar {
            content.badge(count)
        } else {
            content
                .overlay(alignment: .topTrailing) {
                    if showsBadge {
                        BrowserUtilityNotificationBadge(
                            count: count,
                            tint: tint,
                            progress: progress,
                            isTransferring: isTransferring
                        )
                        .animation(CrestMotion.contentState, value: isTransferring)
                        .offset(
                            x: BrowserUtilitySwitcherLayout.notificationBadgeOffset,
                            y: -BrowserUtilitySwitcherLayout.notificationBadgeOffset
                        )
                    }
                }
                .zIndex(showsBadge ? 1 : 0)
        }
    }

    private var showsBadge: Bool {
        count > 0 || isTransferring
    }
}
