import SwiftUI

struct BrowserLockedLinkRoutesSection: View {
    let spaces: [SpaceModel]
    let spaceAccess: BrowserSpaceAccessController

    var body: some View {
        Section {
            ForEach(spaces) { space in
                BrowserSettingsPrivateSpaceAccessRow(
                    space: space,
                    accessController: spaceAccess
                )
            }
        } header: {
            Text("Routing")
        } footer: {
            CrestFormFootnote("Unlock these Spaces to see the routes that open in them.")
        }
        .accessibilityIdentifier("settings-private-link-routes")
    }
}

extension BrowserStore {
    /// A route pattern names a site used in its destination Space.
    var lockedRouteDestinationSpaces: [SpaceModel] {
        let ids = Set(linkPreferences.preferences.routes.map(\.destinationSpaceID))
        return spaceModels.filter { ids.contains($0.id) && $0.isLocked }
    }
}
