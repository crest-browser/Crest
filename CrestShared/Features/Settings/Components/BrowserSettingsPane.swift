import SwiftUI

/// Shared sections use an adaptive canvas in browser tabs and a grouped Form
/// in compact Settings sheets, without duplicating preference bindings.
struct BrowserSettingsPane<Content: View>: View {
    let destination: BrowserSettingsDestination
    /// Sections the page draws only once they're shown, which a settings
    /// link to one of them shows.
    let hidden: BrowserSettingsTargetPage.Hidden?
    @ViewBuilder let content: Content

    init(
        _ destination: BrowserSettingsDestination,
        hidden: BrowserSettingsTargetPage.Hidden? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.destination = destination
        self.hidden = hidden
        self.content = content()
    }

    var body: some View {
        BrowserPlatformSettingsPaneContainer(destination: destination) {
            content
        }
        .browserSettingsTargetPage(destination, hidden: hidden)
    }
}
