import Foundation

/// A request to show a settings destination.
struct BrowserSettingsDestinationRequest: BrowserSettingsRequest {
    // MARK: - Types

    enum Section: Hashable {
        case pictureInPicture
    }

    // MARK: - Variables

    let destination: BrowserSettingsDestination
    var section: Section?
    var pictureInPicturePreviewSpace: BrowserSpaceRuntimeAssignment?

    // MARK: - Actions - Route

    @MainActor
    func apply(to tabState: BrowserSettingsTabState, spaceID: UUID?, catalog: SettingsCatalogAnswer) {
        guard let path = catalog.path(to: destination) else { return }
        if let tab = path.spaceTab {
            if let spaceID { tabState.showSpace(spaceID, tab: tab) }
            return
        }
        tabState.navigation.selection = .destination(path.page)
        guard path.page == destination else { return }
        tabState.requestedSection = section
        tabState.pictureInPicturePreviewSpace = pictureInPicturePreviewSpace
    }
}
