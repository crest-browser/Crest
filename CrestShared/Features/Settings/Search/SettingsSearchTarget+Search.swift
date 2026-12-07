import Foundation

extension SettingsSearchTarget: Hashable {
    // MARK: - Variables

    /// The page whose row a search lists this section's result under: the
    /// page it is on, or the page that opens it, where it has no row of its
    /// own. A section of a Space's page has none.
    var listingDestination: SettingsDestination? {
        spaceTab == nil ? (destination.parent ?? destination) : nil
    }

    // MARK: - Actions - Pages

    /// Whether the page for `destination`, drawn on `spaceTab` of a Space's
    /// page or on its own when that is nil, draws this section.
    func isDrawn(by destination: SettingsDestination, on spaceTab: SettingsSpaceTab?) -> Bool {
        if let tab = self.spaceTab { return tab == spaceTab }
        return spaceTab == nil && self.destination.drawingPage == destination
    }

    // MARK: - Actions - Identity

    func hash(into hasher: inout Hasher) {
        hasher.combine(destination)
        hasher.combine(section)
        hasher.combine(spaceTab)
    }
}
