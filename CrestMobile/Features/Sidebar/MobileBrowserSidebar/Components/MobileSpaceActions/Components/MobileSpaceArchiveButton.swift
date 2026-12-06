import SwiftUI

/// The archive button where the Space's lists come up as sheets: it opens the
/// Library on the archive, and downloads get a button of their own beside it.
struct MobileSpaceArchiveButton: View {
    let archivedTabCount: Int
    let showArchive: () -> Void

    var body: some View {
        Button(action: showArchive) {
            MobileSpaceUtilityButtonLabel(title: "Archive", systemImage: "archivebox")
        }
        .foregroundStyle(.primary)
        .accessibilityLabel("Archive")
        .accessibilityValue(String(localized: "\(archivedTabCount) archived tabs"))
        .accessibilityIdentifier("archive-button")
    }
}
