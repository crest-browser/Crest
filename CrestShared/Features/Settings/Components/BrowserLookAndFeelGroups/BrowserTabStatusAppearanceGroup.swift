import SwiftUI

/// How tabs show what their pages are doing, such as playing sound or being
/// shared, on every Space on this device.
struct BrowserTabStatusAppearanceGroup: View {
    @Bindable private var appearance = BrowserDeviceAppearanceStore.shared
    @Environment(\.browserSettingsRowFilter) private var filter

    var body: some View {
        // Drawn even with nothing to show, as an empty section, so a search
        // result can still scroll to it and to the groups after it.
        group(settings: filter.settings(rows))
    }

    private func group(settings: [CrestResettableSetting]) -> some View {
        CrestSettingsGroup(Text(BrowserSettingsSection.tabStatus.title), settings: settings, isShown: !settings.isEmpty)
        {
            CrestSettingRow("Status", setting: style.resettable("Status")) {
                Picker("Status", selection: style.binding) {
                    Text("Badge").tag(BrowserTabAppearance.StatusStyle.badge)
                    Text("Replace Icon").tag(BrowserTabAppearance.StatusStyle.icon)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel("Status")
            }
            .settingsRow(.tabStatus)
            CrestSettingRow("Audio visualizer", setting: visualizer.resettable("Audio visualizer")) {
                Toggle("Audio visualizer", isOn: visualizer.binding)
                    .labelsHidden()
            }
            .settingsRow(.audioVisualizer)
        }
    }

    private var style: CrestSettingValue<BrowserTabAppearance.StatusStyle> {
        CrestSettingValue($appearance.tabs.statusStyle, default: BrowserLookAndFeelDefaults.tabs.statusStyle)
    }

    private var visualizer: CrestSettingValue<Bool> {
        CrestSettingValue(
            $appearance.tabs.showsAudioVisualizer,
            default: BrowserLookAndFeelDefaults.tabs.showsAudioVisualizer)
    }

    private var rows: [(BrowserSettingsRow, CrestResettableSetting)] {
        [(.tabStatus, style.resettable("Status")), (.audioVisualizer, visualizer.resettable("Audio visualizer"))]
    }
}
