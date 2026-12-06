import Observation
import SwiftUI

/// The section of a settings page a search result or a route asked Settings
/// to open, until the page has scrolled to it. Each request is numbered, so
/// choosing the same result again scrolls again.
@MainActor @Observable
final class BrowserSettingsSectionRequest {
    // MARK: - Variables

    /// Where the page is asked to open, or nil once it got there.
    private(set) var target: SettingsSearchTarget?

    /// Counts the requests made, the current one included.
    private(set) var revision = 0

    // MARK: - Actions - Requesting

    /// Asks the page that shows `target` to scroll to it.
    func open(_ target: SettingsSearchTarget) {
        self.target = target
        revision += 1
    }

    /// Lets go of request `revision` once its page is done with it. A newer
    /// request is left to run.
    func finish(_ revision: Int) {
        if self.revision == revision { target = nil }
    }

    /// Lets go of a request for `section`, which its page shows whole, with
    /// nothing to scroll to.
    func arrive(at section: SettingsSection) {
        guard let target, target.section == section else { return }
        self.target = nil
    }

    /// Drops the request, as when the person chooses another page before
    /// the page it was for opened.
    func cancel() {
        target = nil
    }
}

extension EnvironmentValues {
    /// The request that opens a section of the page being drawn.
    @Entry var browserSettingsSectionRequest: BrowserSettingsSectionRequest? = nil

    /// Where a search result or route is opening the page being drawn, while
    /// it is on its way: a folded part of the page opens for it, and a page
    /// that shows one of its parts at a time shows the part that draws it.
    @Entry var browserSettingsOpeningTarget: SettingsSearchTarget? = nil

    /// The tab of a Space's page being drawn, or nil outside a Space's page.
    @Entry var browserSettingsSpaceTab: SettingsSpaceTab? = nil
}
