import SwiftUI

/// Looks for a shortcut by words or by pressing its keys, and puts every one
/// back.
struct BrowserShortcutSettingsControls: View {
    // MARK: - Variables

    @Bindable var model: BrowserShortcutSettingsModel
    let requestReset: () -> Void

    // MARK: - Actions - Drawing

    var body: some View {
        HStack(spacing: CrestSpacing.small) {
            // One takes the other's place, and both are as tall.
            if let search = model.keySearch {
                BrowserShortcutKeySearchField(model: model, search: search)
            } else {
                CrestSearchField(
                    LocalizedStringKey(BrowserShortcutSettingsPresentation.searchPrompt.key), text: $model.searchText
                )
                .accessibilityIdentifier(BrowserShortcutSettingsAccessibilityID.search)
            }

            Button(action: model.toggleKeySearch) {
                Label("Find by Keys", systemImage: "keyboard")
            }
            .buttonStyle(
                CrestChromeButtonStyle(
                    controlSize: BrowserShortcutSettingsMetrics.findByKeysSize, showsRestingFill: true,
                    isSelected: model.keySearch != nil)
            )
            .help("Press a combination to see what it does")
            .accessibilityAddTraits(model.keySearch == nil ? [] : .isSelected)
            .accessibilityIdentifier(BrowserShortcutSettingsAccessibilityID.findByKeys)

            Button(BrowserShortcutSettingsPresentation.resetCrest, action: requestReset)
                .disabled(!model.hasCustomizations)
                .fixedSize()
                .accessibilityIdentifier(BrowserShortcutSettingsAccessibilityID.resetAll)
        }
    }
}

/// Stands where the search field does while the person looks for a
/// combination: it waits for the keys, then shows them.
private struct BrowserShortcutKeySearchField: View {
    // MARK: - Variables

    let model: BrowserShortcutSettingsModel
    let search: BrowserShortcutKeySearch

    // MARK: - Actions - Drawing

    var body: some View {
        HStack(spacing: CrestSpacing.small) {
            Image(systemName: "keyboard")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            if let holders = search.holders {
                CrestKeyCaps(caps: holders.caps)
            } else {
                Text("Press the Keys to Find")
                    .foregroundStyle(.secondary)
                    .background {
                        BrowserShortcutKeyCatcher(
                            receive: { shortcut in shortcut.map(model.search) },
                            clear: nil,
                            end: model.endKeySearch)
                    }
            }
            Spacer(minLength: 0)
            Button(action: model.toggleKeySearch) {
                Label("Clear Search", systemImage: "xmark.circle.fill")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(CrestChromeButtonStyle.circle(diameter: CrestFieldMetrics.clearControlDiameter))
        }
        .crestFieldSurface(isFocused: search.holders == nil, minHeight: CrestFieldMetrics.pointerSearchHeight)
    }
}
