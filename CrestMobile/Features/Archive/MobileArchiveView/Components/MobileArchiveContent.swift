import SwiftUI

struct MobileArchiveContent: View {
    let space: SpaceModel?
    let browser: BrowserStore
    let favicons: FaviconAssets
    let restoreArchivedTab: (UUID) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            MobileUtilityList(
                surface: .archive, space: space, browser: browser,
                actions: BrowserUtilityListActions(restoreArchivedTab: { tabID, _ in restoreAndDismiss(tabID) }),
                favicons: favicons
            )
            .navigationTitle("\(space?.settings.name ?? "Space") Archive")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: dismiss.callAsFunction)
                }
            }
        }
    }

    private func restoreAndDismiss(_ tabID: UUID) {
        restoreArchivedTab(tabID)
        dismiss()
    }
}
