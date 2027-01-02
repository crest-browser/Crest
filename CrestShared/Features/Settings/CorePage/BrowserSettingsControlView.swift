import SwiftUI

struct BrowserSettingsControlView: View {
    // MARK: - Variables

    let row: SettingsRow
    let presenter: BrowserSettingsPagePresenter
    #if os(iOS)
        let surfaces: BrowserSettingsSurfaceViews
    #endif

    // MARK: - Actions - Drawing

    var body: some View {
        row.control.drawn(by: self)
            .crestAccessibilityIdentifier(row.style.showsReset ? nil : row.item.accessibilityIdentifier)
            .disabled(!row.isEnabled)
    }
}

extension BrowserSettingsControlView {
    @ViewBuilder
    func settingsSwitchControl(_ value: SettingsSwitchControl) -> some View {
        let binding = Binding(get: { value.isOn }, set: { _ in presenter.commit(value.toggle) })
        if row.style.showsReset {
            CrestSettingRow(LocalizedStringKey(row.title), setting: resettable, wrapsTitle: true) {
                Toggle(row.title, isOn: binding)
                    .labelsHidden()
                    .crestAccessibilityIdentifier(row.item.accessibilityIdentifier)
            }
        } else {
            Toggle(isOn: binding) {
                Text(row.title)
                if let subtitle = row.subtitle { Text(subtitle) }
            }
        }
    }

    @ViewBuilder
    func settingsSegmentedControl(_ value: SettingsSegmentedControl) -> some View {
        if row.style.showsReset, let note = row.note, note.keepsRoom {
            let selected = value.options.first(where: \.isSelected)?.title ?? ""
            CrestCustomizedChoiceRow(
                title: LocalizedStringKey(row.title), setting: resettable, note: Text(note.text),
                isCustomized: note.applies
            ) {
                picker(value.options)
                    .accessibilityValue(note.applies ? Text("\(selected), customized") : Text(selected))
                    .crestAccessibilityIdentifier(row.item.accessibilityIdentifier)
            }
        } else if row.style.showsReset {
            CrestSettingRow(LocalizedStringKey(row.title), setting: resettable) {
                HStack(spacing: CrestSpacing.small) {
                    if let note = row.note { Text(note.text).foregroundStyle(.secondary) }
                    picker(value.options)
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .fixedSize()
                        .crestAccessibilityIdentifier(row.item.accessibilityIdentifier)
                }
            }
        } else {
            picker(value.options).pickerStyle(.segmented)
        }
    }

    var resettable: CrestResettableSetting {
        CrestResettableSetting(title: LocalizedStringKey(row.title), isDefault: row.reset == nil) {
            if let reset = row.reset { presenter.commit(reset) }
        }
    }

    func picker(_ options: [SettingsOption]) -> some View {
        Picker(
            selection: Binding(
                get: { options.firstIndex(where: \.isSelected) },
                set: { index in
                    guard let index, options.indices.contains(index) else { return }
                    #if os(iOS)
                        surfaces.dismissKeyboard?()
                    #endif
                    presenter.commit(options[index].select)
                }
            )
        ) {
            ForEach(options.indices, id: \.self) { index in
                #if os(iOS)
                    optionLabel(options[index]).tag(Optional(index))
                #else
                    Text(options[index].title).tag(Optional(index))
                #endif
            }
        } label: {
            Text(row.title)
            if let subtitle = row.subtitle { Text(subtitle) }
        }
    }
}

extension SettingsControl {
    @MainActor @ViewBuilder func drawn(by drawer: BrowserSettingsControlView) -> some View {
        switch self {
        case .settingsSegmentedControl(let value): drawer.settingsSegmentedControl(value)
        case .settingsSwitchControl(let value): drawer.settingsSwitchControl(value)
        case .settingsDestinationControl, .settingsSpaceLinksControl: EmptyView()
        #if os(iOS)
            case .settingsActionControl(let value): drawer.settingsActionControl(value)
            case .settingsLinkControl(let value): drawer.settingsLinkControl(value)
            case .settingsMenuControl(let value): drawer.settingsMenuControl(value)
            case .settingsNumberControl(let value):
                BrowserSettingsNumberView(row: drawer.row, number: value, presenter: drawer.presenter)
            case .settingsSurfaceControl(let value): value.surface.drawn(by: drawer.surfaces)
        #else
            case .settingsActionControl, .settingsLinkControl, .settingsMenuControl, .settingsNumberControl,
                .settingsSurfaceControl:
                EmptyView()
        #endif
        }
    }
}
