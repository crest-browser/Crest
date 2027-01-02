import Foundation
import Observation

/// Tracks the chosen folder for one Space while the native picker is open.
@Observable
@MainActor
final class BrowserSpaceDownloadSettingsModel {
    // MARK: - Variables

    /// The folder the person chose, or nil while files go to the platform's own.
    private(set) var chosenDirectoryName: String?
    private(set) var errorMessage: String?

    /// The Space the section last showed, whose error another Space's section
    /// does not show.
    @ObservationIgnored private var shownSpaceID: UUID?
    @ObservationIgnored private let preferences: BrowserPlatformDownloadPreferences

    // MARK: - Initializers

    init(preferences: BrowserPlatformDownloadPreferences = .shared) {
        self.preferences = preferences
    }

    // MARK: - Actions - Settings

    func refresh(for spaceID: UUID) {
        if spaceID != shownSpaceID {
            shownSpaceID = spaceID
            errorMessage = nil
        }
        chosenDirectoryName = preferences.directoryDisplayName(for: spaceID)
    }

    // MARK: - Mutators

    /// Keeps the folder a picker opened for the Space it was chosen for,
    /// which the section may no longer show by then.
    func keepDirectory(_ url: URL, for spaceID: UUID) {
        let isShown = spaceID == shownSpaceID
        do {
            try preferences.rememberDirectory(url, for: spaceID)
            if isShown { errorMessage = nil }
        } catch {
            if isShown { errorMessage = String(localized: "Crest couldn’t keep access to this folder.") }
        }
        if isShown { refresh(for: spaceID) }
    }

    func resetDirectory(for spaceID: UUID) {
        preferences.clearDirectory(for: spaceID)
        errorMessage = nil
        refresh(for: spaceID)
    }
}
