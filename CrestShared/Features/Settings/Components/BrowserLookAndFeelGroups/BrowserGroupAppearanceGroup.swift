import SwiftUI

/// How groups read in every Space on this device. By default a group shows
/// its name alone and lights up with its tabs on hover.
struct BrowserGroupAppearanceGroup: View {
    @Bindable private var appearance = BrowserDeviceAppearanceStore.shared
    @Environment(\.browserSettingsRowFilter) private var filter

    var body: some View {
        // Drawn even with nothing to show, as an empty section, so a search
        // result can still scroll to it and to the groups after it.
        group(settings: filter.settings(rows))
    }

    private func group(settings: [CrestResettableSetting]) -> some View {
        CrestSettingsGroup(
            Text(BrowserSettingsSection.groupAppearance.title), settings: settings, isShown: !settings.isEmpty
        ) {
            CrestSettingRow("Tint Group Name", setting: titles.resettable("Tint Group Name")) {
                Toggle("Tint Group Name", isOn: titles.binding)
                    .labelsHidden()
                    .accessibilityIdentifier("group-tint-title")
            }
            .settingsRow(.groupTintTitle)
            CrestSettingRow(
                "Always show group highlights", setting: highlights.resettable("Always show group highlights")
            ) {
                Toggle("Always show group highlights", isOn: highlights.binding)
                    .labelsHidden()
                    .accessibilityIdentifier("group-always-show-highlights")
            }
            .settingsRow(.groupHighlights)
            CrestSettingRow("Show group tab counts", setting: counts.resettable("Show group tab counts")) {
                Toggle("Show group tab counts", isOn: counts.binding)
                    .labelsHidden()
                    .accessibilityIdentifier("group-show-tab-counts")
            }
            .settingsRow(.groupTabCounts)
            CrestSettingRow("Show group color borders", setting: borders.resettable("Show group color borders")) {
                Toggle("Show group color borders", isOn: borders.binding)
                    .labelsHidden()
                    .accessibilityIdentifier("group-show-color-borders")
            }
            .settingsRow(.groupBorders)
        }
    }

    private var rows: [(BrowserSettingsRow, CrestResettableSetting)] {
        [
            (.groupTintTitle, titles.resettable("Tint Group Name")),
            (.groupHighlights, highlights.resettable("Always show group highlights")),
            (.groupTabCounts, counts.resettable("Show group tab counts")),
            (.groupBorders, borders.resettable("Show group color borders")),
        ]
    }

    private var titles: CrestSettingValue<Bool> {
        CrestSettingValue($appearance.groupsTintTitle, default: BrowserLookAndFeelDefaults.groupsTintTitle)
    }

    private var highlights: CrestSettingValue<Bool> {
        CrestSettingValue($appearance.groupsAlwaysVisible, default: BrowserLookAndFeelDefaults.groupsAlwaysVisible)
    }

    private var counts: CrestSettingValue<Bool> {
        CrestSettingValue($appearance.groupsShowTabCounts, default: BrowserLookAndFeelDefaults.groupsShowTabCounts)
    }

    private var borders: CrestSettingValue<Bool> {
        CrestSettingValue($appearance.groupsShowBorders, default: BrowserLookAndFeelDefaults.groupsShowBorders)
    }
}
