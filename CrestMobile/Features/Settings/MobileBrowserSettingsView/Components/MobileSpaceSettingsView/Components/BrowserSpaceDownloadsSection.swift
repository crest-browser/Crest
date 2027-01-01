import SwiftUI

struct BrowserSpaceDownloadsSection: View {
    // MARK: - Variables

    let spaceID: UUID
    let downloads: BrowserSpaceDownloadSettingsModel
    @Environment(\.mobileWindowAnchor) private var windowAnchor

    // MARK: - Actions - Drawing

    var body: some View {
        Section("Downloads") {
            LabeledContent("Download location") {
                Text(downloads.chosenDirectoryName ?? String(localized: "Crest"))
                    .foregroundStyle(.secondary)
            }
            Button("Choose Folder…", action: chooseDirectory)
                .accessibilityIdentifier("space-download-choose-folder")
            Button("Use Crest Folder") { downloads.resetDirectory(for: spaceID) }
                .disabled(downloads.chosenDirectoryName == nil)
                .accessibilityIdentifier("space-download-reset-folder")
            if let error = downloads.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(CrestColor.danger)
            }
        }
    }

    // MARK: - Actions - Folder

    private func chooseDirectory() {
        let picker = MobileDownloadFolderPickerController { [weak downloads, spaceID] url in
            guard let url else { return }
            downloads?.keepDirectory(url, for: spaceID)
        }
        MobileBrowserDialogPresenter(in: windowAnchor).present(picker, fallback: {})
    }
}
