import SwiftUI

/// On macOS 27 the form spans the page, while older systems center it in a column.
struct BrowserSettingsFormLayout: ViewModifier {
    @Environment(\.browserSettingsTabState) private var tabState
    @Environment(\.browserSettingsScrollKey) private var scrollKey
    @Environment(\.browserSettingsColumnWidth) private var columnWidth
    @State private var standaloneScroll = BrowserNativeScrollState()
    let destination: BrowserSettingsDestination

    func body(content: Content) -> some View {
        let form =
            content
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .browserNativeScrollState(tabState?.scroll(forKey: scrollKey ?? destination.name) ?? standaloneScroll)
        Group {
            if #available(macOS 27, *) {
                form
                    .modifier(BrowserSettingsPageWideColumn(columnWidth: shownColumnWidth))
            } else {
                BrowserSettingsColumnLayout(columnWidth: shownColumnWidth) {
                    form
                }
            }
        }
        .accessibilityIdentifier("settings-form-\(destination.name)")
    }

    private var shownColumnWidth: CGFloat {
        columnWidth ?? BrowserSettingsLayout.formColumnWidth
    }
}
