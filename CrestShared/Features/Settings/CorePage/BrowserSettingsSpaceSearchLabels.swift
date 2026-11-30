import SwiftUI

/// Resolves the artwork for the Space's core-provided search choices.
@MainActor
struct BrowserSettingsSpaceSearchLabels {
    // MARK: - Variables

    let browser: BrowserStore
    let space: SpaceModel

    // MARK: - Actions - Drawing

    func label(at index: Int, title: String) -> BrowserSearchProviderIdentityLabel? {
        let catalog = BrowserSearchCatalog(core: browser.core)
        var providers = catalog.defaultChoices
        if !space.settings.browsingPreferences.followsDefaultSearch,
            let selected = catalog.search(of: space.id, in: browser.profileSettingsBrowser.family.workspaceID)?
                .provider,
            !providers.contains(selected)
        {
            providers.append(selected)
        }
        let provider =
            index == 0
            ? catalog.defaultProvider(isPrivate: browser.isPrivateBrowsing)
            : providers.indices.contains(index - 1) ? providers[index - 1] : nil
        return provider.map {
            BrowserSearchProviderIdentityLabel(provider: $0, profileID: space.profileID, title: title)
        }
    }
}
