import SwiftUI

/// The build at a glance over the Settings sidebar, in the icon the person
/// chose and with the engine the build runs pages in.
struct BrowserSettingsBuildHeader: View {
    @Environment(\.browserMacWindows) private var windows

    var body: some View {
        BrowserSettingsBuildSummary(engine: windows?.engineCredits) {
            // Redrawn whenever the icon choice changes, as the custom
            // icon's colors do while a person picks them.
            BrowserPlatformCurrentAppIcon()
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
    }
}
