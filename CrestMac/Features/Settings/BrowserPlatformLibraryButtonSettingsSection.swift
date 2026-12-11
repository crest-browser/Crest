import SwiftUI

/// Where the sidebar shows the Library button, whether it shows the button that
/// hides the sidebar, and which of the Library's views the Library button opens
/// on. The choices are this device's, for every Space and window.
struct BrowserPlatformLibraryButtonSettingsSection: View {
    // MARK: - Variables

    @Bindable private var appearance = BrowserDeviceAppearanceStore.shared

    var body: some View {
        let location = CrestSettingValue(
            $appearance.libraryButtonLocation, default: BrowserLookAndFeelDefaults.libraryButtonLocation)
        let opens = CrestSettingValue(
            $appearance.libraryButtonOpens, default: BrowserLookAndFeelDefaults.libraryButtonOpens)
        let showsButton = CrestSettingValue(
            $appearance.showsSidebarButton, default: BrowserLookAndFeelDefaults.showsSidebarButton)
        let showsButtonSetting = showsButton.resettable("Show sidebar button")
        let locationSetting = location.resettable("Library button location")
        let opensSetting = opens.resettable("Open Library to")
        CrestSettingsGroup("Sidebar", settings: [showsButtonSetting, locationSetting, opensSetting]) {
            CrestSettingRow("Show sidebar button", setting: showsButtonSetting) {
                Toggle("Show sidebar button", isOn: showsButton.binding)
                    .labelsHidden()
                    .accessibilityIdentifier("shows-sidebar-button")
            }
            CrestSettingRow("Library button location", setting: locationSetting) {
                Picker("Library button location", selection: location.binding) {
                    ForEach(BrowserLibraryButtonLocation.all) { candidate in
                        Text(candidate.title).tag(candidate)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .accessibilityIdentifier("library-button-location")
            }
            CrestSettingRow("Open Library to", setting: opensSetting) {
                Picker("Open Library to", selection: opens.binding) {
                    ForEach(Self.views) { view in
                        Text(view.title).tag(view)
                    }
                }
                .labelsHidden()
                .fixedSize()
                .accessibilityIdentifier("library-button-opens")
            }
        }
    }

    /// The Library itself, today's choice, and then its own views.
    private static let views =
        [BrowserUtilitySurface.library] + BrowserUtilitySurface.libraryViews.filter { $0 != .library }
}
