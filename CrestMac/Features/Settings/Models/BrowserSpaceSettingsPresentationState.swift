import Foundation
import Observation

/// The Settings request last made: the page to show and the Space whose
/// Settings tab shows it.
@Observable
@MainActor
final class BrowserSpaceSettingsPresentationState {
    // MARK: - Static Variables

    /// The number the latest request took, in any window. A Space's Settings
    /// tab is shared by every window over its workspace and outlives each of
    /// them, and it takes only a request newer than the last one it took, so
    /// every window numbers its requests from this one sequence.
    private static var latestRevision = 0

    // MARK: - Variables

    private(set) var request: any BrowserSettingsRequest = BrowserSettingsSpaceRequest(tab: .appearance)
    private(set) var requestedAssignment: BrowserSpaceRuntimeAssignment?
    /// The search the request carries over from the Settings tab it came from.
    private(set) var searchText: String?
    private(set) var revision = 0

    var requestedSpaceID: UUID? { requestedAssignment?.spaceID }

    // MARK: - Actions - Presenting

    func present(assignment: BrowserSpaceRuntimeAssignment) {
        present(BrowserSettingsSpaceRequest(tab: .appearance), assignment: assignment)
    }

    /// Presents `destination`, scrolled to `target` on arrival. A destination
    /// whose subject belongs to one Space opens that Space's page, at its top.
    func present(
        _ destination: BrowserSettingsDestination,
        target: BrowserSettingsTarget? = nil,
        assignment: BrowserSpaceRuntimeAssignment
    ) {
        let request: any BrowserSettingsRequest =
            BrowserSpaceSettingsTab.holding(destination).map { BrowserSettingsSpaceRequest(tab: $0) }
            ?? BrowserSettingsDestinationRequest(destination: destination, target: target)
        present(request, assignment: assignment)
    }

    /// Presents the page `link` names, scrolled to its section or row. A link
    /// without a page, or with one `state` doesn't offer, presents nothing,
    /// so Settings opens where it was. Answers whether it presented a page.
    @discardableResult
    func present(
        _ link: SettingsLink, offeredIn state: CoreState, assignment: BrowserSpaceRuntimeAssignment
    ) -> Bool {
        // More Customization is drawn inside Appearance, which shows its rows.
        let destination = link.destination == .moreCustomization ? .lookAndFeel : link.destination
        guard let destination, destination.isProvided(in: state) else { return false }
        let target = link.section.map { BrowserSettingsTarget(section: $0, item: link.item) }
        present(destination, target: target, assignment: assignment)
        return true
    }

    func present(
        _ request: any BrowserSettingsRequest,
        assignment: BrowserSpaceRuntimeAssignment,
        searchText: String? = nil
    ) {
        self.request = request
        requestedAssignment = assignment
        self.searchText = searchText
        Self.latestRevision &+= 1
        revision = Self.latestRevision
    }

    // MARK: - Actions - Reading

    func requestedSpaceID(in browser: BrowserStore) -> UUID? {
        guard let requestedAssignment else { return nil }
        return browser.spaceModel(matching: requestedAssignment)?.id
    }
}
