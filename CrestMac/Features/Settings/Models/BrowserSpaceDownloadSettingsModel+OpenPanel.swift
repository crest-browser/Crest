import AppKit

extension BrowserSpaceDownloadSettingsModel {
    // MARK: - Actions - Settings

    /// The page can close, lock, or move to another profile while its folder picker is open.
    func chooseDirectory(for space: SpaceModel, whileCurrent current: () -> Bool) async {
        let panel = NSOpenPanel()
        panel.title = String(localized: "Choose Download Folder for \(space.settings.name)")
        panel.prompt = String(localized: "Choose")
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.resolvesAliases = true

        let response = await withCheckedContinuation { continuation in
            panel.begin { continuation.resume(returning: $0) }
        }
        guard response == .OK, let directory = panel.url, current() else { return }
        keepDirectory(directory, for: space.id)
    }
}
