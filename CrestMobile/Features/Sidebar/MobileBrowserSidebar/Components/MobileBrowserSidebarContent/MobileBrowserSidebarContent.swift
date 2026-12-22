import SwiftUI

struct MobileBrowserSidebarContent: View {
    let configuration: MobileBrowserSidebarContentConfiguration

    var body: some View {
        MobileBrowserSidebarBottomChromeLayout(configuration: configuration) {
            MobileBrowserSidebarPager(configuration: configuration)
        }
    }
}
