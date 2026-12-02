import SwiftUI

struct BrowserLinkRoutingSettingsSection: View {
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController
    let links: BrowserLinkPreferenceStore

    var body: some View {
        if lockedRouteDestinationSpaces.isEmpty {
            BrowserLinkRoutingSection(
                routes: links.preferences.routes,
                spaces: availableSpaces,
                selectedSpaceID: resolvedSelectedSpaceID,
                updateRoute: updateRoute,
                remove: links.removeRoute,
                move: links.moveRoute,
                add: links.addRoute
            )
        } else {
            Section {
                ForEach(lockedRouteDestinationSpaces) { space in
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

    private var availableSpaces: [SpaceModel] {
        browser.spaceModels.filter { !browser.isDeleting($0.id) }
    }

    private var resolvedSelectedSpaceID: UUID {
        resolvedSpaceID(preferring: browser.selectedSpaceID)
    }

    /// The Space links open in: the preferred one while it is available, then
    /// the selected one, then the first available Space.
    private func resolvedSpaceID(preferring preferredSpaceID: UUID?) -> UUID {
        let spaces = availableSpaces
        let selectedSpaceID = browser.selectedSpaceID
        if let preferredSpaceID, spaces.contains(where: { $0.id == preferredSpaceID }) {
            return preferredSpaceID
        }
        if spaces.contains(where: { $0.id == selectedSpaceID }) {
            return selectedSpaceID
        }
        return spaces.first?.id ?? selectedSpaceID
    }

    /// The locked Spaces some route opens links in: while one is locked, the
    /// routes stay hidden, since their patterns name the sites it is used for.
    private var lockedRouteDestinationSpaces: [SpaceModel] {
        let destinationIDs = Set(links.preferences.routes.map(\.destinationSpaceID))
        return browser.spaceModels.filter { destinationIDs.contains($0.id) && spaceAccess.isLocked($0) }
    }

    private func updateRoute(
        _ routeID: UUID,
        _ field: BrowserLinkRouteFieldUpdate
    ) {
        links.updateRoute(routeID, field: field)
    }
}
