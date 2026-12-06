import Foundation

/// A request to show a settings destination.
struct BrowserSettingsDestinationRequest: BrowserSettingsRequest {
    // MARK: - Variables

    let destination: BrowserSettingsDestination
    /// The section of the destination's page to open at, if any.
    var section: SettingsSection?
    var pictureInPicturePreviewSpace: BrowserSpaceRuntimeAssignment?

    // MARK: - Actions - Route

    @MainActor
    func apply(to tabState: BrowserSettingsTabState, spaceID: UUID?) {
        tabState.navigation.selection = .destination(destination)
        if let section {
            tabState.sectionRequest.open(
                SettingsSearchTarget(destination: destination, section: section, spaceTab: nil))
        }
        tabState.pictureInPicturePreviewSpace = pictureInPicturePreviewSpace
    }
}
