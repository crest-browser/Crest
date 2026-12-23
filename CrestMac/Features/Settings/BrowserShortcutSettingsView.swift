import SwiftUI

struct BrowserShortcutSettingsView: View {
    @Environment(\.browserSettingsTabState) private var tabState
    @State private var model: BrowserShortcutSettingsModel

    init(shortcuts: BrowserShortcutStore) {
        self.init(model: BrowserShortcutSettingsModel(shortcuts: shortcuts))
    }

    init(model: BrowserShortcutSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        BrowserShortcutSettingsContent(model: tabState?.retainShortcuts(model) ?? model)
    }
}

private struct BrowserShortcutSettingsContent: View {
    @Bindable var model: BrowserShortcutSettingsModel
    @State private var showsResetConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: CrestSpacing.medium) {
            BrowserShortcutSettingsControls(model: model, requestReset: { showsResetConfirmation = true })

            CrestFillingSegmentedPicker(
                title: "Show Shortcuts", choices: ShortcutFilter.all, selection: $model.filter
            ) { filter in
                String(localized: filter.title)
            }
            .accessibilityIdentifier(BrowserShortcutSettingsAccessibilityID.filter)

            BrowserShortcutList(model: model)

            Text(BrowserShortcutSettingsPresentation.guidance)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: BrowserSettingsLayout.formColumnWidth, maxHeight: .infinity, alignment: .topLeading)
        .padding(.vertical, CrestSpacing.extraLarge)
        .padding(.horizontal, BrowserSettingsLayout.formMinimumInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .confirmationDialog(
            BrowserShortcutSettingsPresentation.resetAllPrompt,
            isPresented: $showsResetConfirmation,
            titleVisibility: .visible
        ) {
            Button(
                BrowserShortcutSettingsPresentation.resetCrestShortcuts,
                role: .destructive,
                action: model.resetAll
            )
        } message: {
            Text(BrowserShortcutSettingsPresentation.resetAllDetail)
        }
        .onChange(of: model.announcement) { _, announcement in
            if let announcement { AccessibilityNotification.Announcement(announcement.text).post() }
        }
        .onDisappear { model.disappear() }
    }
}

#if DEBUG
    #Preview("Shortcuts") {
        BrowserShortcutSettingsView(shortcuts: BrowserShortcutStore())
            .frame(width: 720, height: 640)
            .background(CrestBrandTheme.canvas)
    }
#endif
