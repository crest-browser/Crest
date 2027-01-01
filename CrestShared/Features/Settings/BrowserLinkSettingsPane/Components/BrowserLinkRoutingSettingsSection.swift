import SwiftUI

struct BrowserLinkRoutingSettingsSection: View {
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController
    var routing: SettingsLinkRoutes?

    var body: some View {
        let locked = browser.lockedRouteDestinationSpaces
        if locked.isEmpty, let routing {
            let links = browser.linkPreferences
            BrowserLinkRoutingSection(
                routes: routing.routes,
                spaces: routing.spaces.compactMap { browser.spaceModel($0.id) },
                selectedSpaceID: routing.selectedSpaceID,
                updateRoute: links.updateRoute,
                remove: links.removeRoute,
                move: links.moveRoute,
                add: links.addRoute
            )
        } else if !locked.isEmpty {
            Section {
                ForEach(locked) { space in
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
}

extension BrowserStore {
    /// A route pattern names a site used in its destination Space.
    var lockedRouteDestinationSpaces: [SpaceModel] {
        let ids = Set(linkPreferences.preferences.routes.map(\.destinationSpaceID))
        return spaceModels.filter { ids.contains($0.id) && $0.isLocked }
    }
}
