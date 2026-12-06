import Observation
import SwiftUI

struct BrowserSettingsTabContent {
    let makeView: @MainActor (BrowserNativeTabRuntime) -> MobileBrowserSettingsView
}

@Observable @MainActor
final class MobileBrowserSettingsState {
    var selection = BrowserSettingsDestination.general {
        didSet { showsDestinationList = false }
    }
    private var showsDestinationList = true
    var searchText = ""
    var path: [BrowserSettingsDestination] = [] {
        didSet {
            if let destination = path.last {
                selection = destination
            } else {
                showsDestinationList = true
                // Back at the list, a section the page didn't reach is let go.
                sectionRequest.cancel()
            }
        }
    }
    /// The section a search result asked the page it opened to scroll to.
    let sectionRequest = BrowserSettingsSectionRequest()

    /// Shows the page that draws `target`, opened at it.
    func open(_ target: SettingsSearchTarget) {
        let page = target.destination.drawingPage
        sectionRequest.open(target)
        selection = page
        if path.last != page { path = [page] }
    }

    func prepareForEmbeddedPresentation() {
        showsDestinationList = false
    }

    func prepareForSheetPresentation() {
        path = showsDestinationList ? [] : [selection]
    }
}
