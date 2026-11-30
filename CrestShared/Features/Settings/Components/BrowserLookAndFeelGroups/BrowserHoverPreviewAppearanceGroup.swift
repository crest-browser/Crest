import SwiftUI

/// Which sidebar rows show a preview card when the pointer rests on them, or
/// a finger holds them, on this device, where the app's windows draw them.
struct BrowserHoverPreviewAppearanceGroup: View {
    // MARK: - Variables

    @Bindable private var appearance = BrowserDeviceAppearanceStore.shared
    @Environment(\.browserSettingsRowFilter) private var filter
    @Environment(\.browserTabPreviewHosting) private var hosting

    var body: some View {
        // Only windows that draw the cards offer to turn them off. Drawn even
        // then, as an empty section, so a search result can still scroll to
        // it and to the groups after it.
        let isOffered = hosting != nil
        group(settings: isOffered ? filter.settings(rows) : [], isOffered: isOffered)
    }

    private func group(settings: [CrestResettableSetting], isOffered: Bool) -> some View {
        CrestSettingsGroup(
            Text(BrowserSettingsSection.hoverPreviews.title), settings: settings, isShown: !settings.isEmpty
        ) {
            if isOffered {
                CrestSettingRow("Tabs", setting: tabs.resettable("Tabs")) {
                    Toggle("Tabs", isOn: tabs.binding)
                        .labelsHidden()
                }
                .settingsRow(.tabHoverPreview)
                CrestSettingRow("Folders", setting: folders.resettable("Folders")) {
                    Toggle("Folders", isOn: folders.binding)
                        .labelsHidden()
                }
                .settingsRow(.folderHoverPreview)
            }
        }
    }

    private var tabs: CrestSettingValue<Bool> {
        CrestSettingValue($appearance.previewsTabsOnHover, default: BrowserLookAndFeelDefaults.previewsTabsOnHover)
    }

    private var folders: CrestSettingValue<Bool> {
        CrestSettingValue(
            $appearance.previewsFoldersOnHover, default: BrowserLookAndFeelDefaults.previewsFoldersOnHover)
    }

    private var rows: [(BrowserSettingsRow, CrestResettableSetting)] {
        [(.tabHoverPreview, tabs.resettable("Tabs")), (.folderHoverPreview, folders.resettable("Folders"))]
    }
}
