import SwiftUI

/// Flies a finished download to the Library button where the sidebar stands
/// beside the page, while the sidebar shows.
struct MobileRegularDownloadFeedbackLayer: View {
    let triggerFrameInGlobal: CGRect?
    let sidebarIsPresented: Bool
    let downloadCenter: BrowserDownloadCenter
    let profileID: UUID?
    let spaceID: UUID?

    var body: some View {
        if let triggerFrameInGlobal, sidebarIsPresented {
            BrowserDownloadFeedbackLayer(
                events: downloadCenter.feedbackEvents,
                profileID: profileID,
                spaceID: spaceID,
                destinationFrameInGlobal: triggerFrameInGlobal
            )
            .zIndex(MobileBrowserRootLayout.utilityLayer + 1)
        }
    }
}
