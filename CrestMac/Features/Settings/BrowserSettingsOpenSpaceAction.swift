import SwiftUI

/// Opens one page of a Space's settings from anywhere inside Settings.
struct BrowserSettingsOpenSpaceAction {
    let open: @MainActor (UUID, BrowserSpaceSettingsTab?, BrowserSettingsSpaceIntent) -> Void

    /// Shows `tab` of the Space, or the page it last showed when nil.
    @MainActor
    func callAsFunction(
        _ id: UUID, tab: BrowserSpaceSettingsTab? = nil, intent: BrowserSettingsSpaceIntent = .none
    ) {
        open(id, tab, intent)
    }
}

extension BrowserSpaceMenuFollower {
    // MARK: - Initializers

    /// What a menu leaves to a page that opens a Space's settings as
    /// `openSpace` does.
    init(
        browser: BrowserStore, spaceAccess: BrowserSpaceAccessController, openSpace: BrowserSettingsOpenSpaceAction,
        requestGroupChange: @escaping (BrowserSpaceGroupChange) -> Void,
        requestDeletion: @escaping (BrowserSpaceDeletionRequest) -> Void,
        showArtworkCredits: @escaping () -> Void = {}
    ) {
        self.init(
            browser: browser, spaceAccess: spaceAccess, rename: { openSpace($0, intent: .rename) },
            editAppearance: { openSpace($0, tab: .appearance) },
            showAddedSubSpace: { openSpace($0, tab: .appearance, intent: .newSpace) },
            requestGroupChange: requestGroupChange, requestDeletion: requestDeletion,
            showArtworkCredits: showArtworkCredits)
    }
}

private struct BrowserSettingsOpenSpaceKey: EnvironmentKey {
    static let defaultValue: BrowserSettingsOpenSpaceAction? = nil
}

extension EnvironmentValues {
    var browserSettingsOpenSpace: BrowserSettingsOpenSpaceAction? {
        get { self[BrowserSettingsOpenSpaceKey.self] }
        set { self[BrowserSettingsOpenSpaceKey.self] = newValue }
    }
}
