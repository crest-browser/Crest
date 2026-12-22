import Foundation
import SwiftUI

struct BrowserDownloadRowAction: View {
    let row: DownloadRowPresentation
    let perform: (BrowserUtilityDownloadAction) -> Void

    /// Engine capabilities offer pause or recovery beside the phase's action.
    var body: some View {
        if let action = row.secondaryAction, let request = action.request(for: row.download.id) {
            actionButton(action) { perform(request) }
        }
        if let request = row.primaryAction.request(for: row.download.id) {
            actionButton(row.primaryAction) { perform(request) }
        } else {
            BrowserDownloadFinishedAction(
                itemID: row.download.id,
                action: row.primaryAction,
                destinations: row.finishedDestinations,
                perform: perform
            )
        }
    }

    private func actionButton(
        _ action: DownloadRowAction,
        perform: @escaping () -> Void
    ) -> some View {
        Button(
            action.title,
            systemImage: action.symbol,
            role: action.isDestructive ? .destructive : nil,
            action: perform
        )
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .frame(
            width: BrowserUtilitySwitcherLayout.buttonSize,
            height: BrowserUtilitySwitcherLayout.buttonSize
        )
    }
}

#if DEBUG
    #Preview("Download actions") {
        let core = CrestCore()
        core.addShowcaseDownloads(profileID: BrowserUtilityListPreviewFixture.assignment.profileID)
        return VStack {
            ForEach(core.state.downloadRows, id: \.download.id) { BrowserDownloadRowAction(row: $0, perform: { _ in }) }
        }.padding()
    }
#endif
