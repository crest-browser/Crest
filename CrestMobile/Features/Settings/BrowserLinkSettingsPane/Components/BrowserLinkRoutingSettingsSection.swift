import SwiftUI

struct BrowserLinkRoutingSettingsSection: View {
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController
    let routing: SettingsLinkRoutes?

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
            BrowserLockedLinkRoutesSection(spaces: locked, spaceAccess: spaceAccess)
        }
    }
}
