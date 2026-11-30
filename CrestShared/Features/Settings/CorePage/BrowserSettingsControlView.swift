import SwiftUI

struct BrowserSettingsControlView: View {
    // MARK: - Variables

    let row: SettingsRow
    let presenter: BrowserSettingsPagePresenter
    let surfaces: BrowserSettingsSurfaceViews
    let openDestination: (SettingsDestination) -> Void
    let openSpace: ((UUID, SettingsSpaceTab) -> Void)?
    var isAppearanceRow = false

    private struct ChoiceIndex: Hashable, Identifiable {
        let id: Int
    }

    // MARK: - Actions - Drawing

    var body: some View {
        row.control.visit(with: self)
            .crestAccessibilityIdentifier(
                row.item == .contentBlockingLevel || isAppearanceRow ? nil : row.item.accessibilityIdentifier
            )
            .disabled(!row.isEnabled)
    }
}

extension BrowserSettingsControlView: SettingsControlVisitor {
    func settingsSwitchControl(_ value: SettingsSwitchControl) -> AnyView {
        let binding = Binding(get: { value.isOn }, set: { _ in presenter.commit(value.toggle) })
        if isAppearanceRow {
            return AnyView(
                CrestSettingRow(LocalizedStringKey(row.title), setting: resettable) {
                    Toggle(row.title, isOn: binding)
                        .labelsHidden()
                        .crestAccessibilityIdentifier(row.item.accessibilityIdentifier)
                }
            )
        }
        return AnyView(
            Toggle(isOn: binding) {
                Text(row.title)
                if let subtitle = row.subtitle { Text(subtitle) }
            }
        )
    }

    func settingsMenuControl(_ value: SettingsMenuControl) -> AnyView {
        if let dismissKeyboard = surfaces.dismissKeyboard,
            [.spaceSearchSuggestions, .currentTabCleanup].contains(row.item),
            let selected = value.options.firstIndex(where: \.isSelected),
            let identifier = row.item.accessibilityIdentifier
        {
            return AnyView(
                BrowserSpaceBrowsingPreferencePicker(
                    title: LocalizedStringKey(row.title),
                    presentation: BrowserPlatformSearchEnginePresentation.pickerStyle,
                    selection: Binding(
                        get: { ChoiceIndex(id: selected) },
                        set: { presenter.commit(value.options[$0.id].select) }
                    ),
                    choices: value.options.indices.map { ChoiceIndex(id: $0) },
                    choiceTitle: { value.options[$0.id].title },
                    accessibilityIdentifier: identifier,
                    dismissKeyboard: dismissKeyboard,
                    choiceLabel: { Text(value.options[$0.id].title) },
                    selectedValue: { Text(value.options[selected].title).foregroundStyle(.secondary) }
                )
            )
        }
        if isAppearanceRow {
            return AnyView(
                CrestSettingRow(LocalizedStringKey(row.title), setting: resettable) {
                    picker(value.options)
                        .labelsHidden()
                        .fixedSize()
                        .crestAccessibilityIdentifier(row.item.accessibilityIdentifier)
                }
            )
        }
        return AnyView(picker(value.options))
    }

    func settingsSegmentedControl(_ value: SettingsSegmentedControl) -> AnyView {
        if row.item == .contentBlockingLevel {
            let title = LocalizedStringKey(row.title)
            let selected = value.options.first(where: \.isSelected)?.title ?? ""
            return AnyView(
                CrestSettingRow(title, setting: resettable) {
                    HStack(spacing: CrestSettingRowMetrics.controlSpacing) {
                        Text(SettingsLabel.customized.text)
                            .font(CrestTypography.metadata)
                            .foregroundStyle(CrestColor.textSecondary)
                            .opacity(row.note == nil ? 0 : 1)
                            .accessibilityHidden(true)
                        picker(value.options)
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .fixedSize()
                            .accessibilityValue(row.note == nil ? Text(selected) : Text("\(selected), customized"))
                            .crestAccessibilityIdentifier(row.item.accessibilityIdentifier)
                    }
                }
            )
        }
        if isAppearanceRow {
            return AnyView(
                CrestSettingRow(LocalizedStringKey(row.title), setting: resettable) {
                    HStack(spacing: CrestSpacing.small) {
                        if let note = row.note { Text(note).foregroundStyle(.secondary) }
                        picker(value.options)
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .fixedSize()
                            .crestAccessibilityIdentifier(row.item.accessibilityIdentifier)
                    }
                }
            )
        }
        return AnyView(picker(value.options).pickerStyle(.segmented))
    }

    func settingsNumberControl(_ value: SettingsNumberControl) -> AnyView {
        AnyView(BrowserSettingsNumberView(row: row, number: value, presenter: presenter))
    }

    func settingsActionControl(_ value: SettingsActionControl) -> AnyView {
        if let label = surfaces.actionLabel?(row.item, value.title) { return label }
        if row.item == .archiveCurrentTabsNow,
            let browser = surfaces.browser, browser.isTemporaryWorkspace, let space = surfaces.space
        {
            return AnyView(Button(value.title) { browser.cleanupCurrentTabs(in: space.id) })
        }
        return AnyView(
            Button(role: value.isDestructive ? .destructive : nil) {
                presenter.commit(value.action)
            } label: {
                if let symbol = value.symbol {
                    Label(value.title, systemImage: symbol)
                } else {
                    Text(value.title)
                }
            }
        )
    }

    func settingsDestinationControl(_ value: SettingsDestinationControl) -> AnyView {
        AnyView(
            Button {
                openDestination(value.destination)
            } label: {
                LabeledContent {
                    CrestFormDisclosureChevron()
                } label: {
                    if row.item == .spaceAutofill {
                        Label(row.title, systemImage: value.destination.symbol)
                    } else {
                        Text(row.title)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        )
    }

    func settingsLinkControl(_ value: SettingsLinkControl) -> AnyView {
        surfaces.linkLabel?(row.item, row.title) ?? AnyView(Button(row.title) { presenter.commit(value.open) })
    }

    func settingsSpaceLinksControl(_ value: SettingsSpaceLinksControl) -> AnyView {
        AnyView(
            ForEach(value.links, id: \.spaceID) { link in
                Button {
                    openSpace?(link.spaceID, link.tab)
                } label: {
                    LabeledContent {
                        CrestFormDisclosureChevron()
                    } label: {
                        Label {
                            Text(link.name)
                        } icon: {
                            if let space = surfaces.browser?.spaceModel(link.spaceID) {
                                BrowserSpaceIdentityIcon(space: space, size: 18)
                            }
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(link.accessibilityIdentifier)
            }
        )
    }

    func settingsSurfaceControl(_ value: SettingsSurfaceControl) -> AnyView {
        value.surface.visit(with: surfaces)
    }

    private var resettable: CrestResettableSetting {
        CrestResettableSetting(title: LocalizedStringKey(row.title), isDefault: row.reset == nil) {
            if let reset = row.reset { presenter.commit(reset) }
        }
    }

    private func picker(_ options: [SettingsOption]) -> some View {
        Picker(
            selection: Binding(
                get: { options.firstIndex(where: \.isSelected) },
                set: { index in
                    guard let index, options.indices.contains(index) else { return }
                    if row.item == .spaceSearch { surfaces.dismissKeyboard?() }
                    presenter.commit(options[index].select)
                }
            )
        ) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                if row.item == .spaceSearch, let browser = surfaces.browser, let space = surfaces.space,
                    let label = BrowserSettingsSpaceSearchLabels(browser: browser, space: space)
                        .label(at: index, title: option.title)
                {
                    label.tag(Optional(index))
                } else if [.defaultSearch, .privateSearch].contains(row.item),
                    let providerLabel = surfaces.searchProviderLabel?(index)
                {
                    providerLabel.tag(Optional(index))
                } else if let icon = option.icon {
                    icon.visit(
                        with: BrowserSettingsOptionLabel(title: option.title, browser: surfaces.browser, option: option)
                    )
                    .tag(Optional(index))
                } else {
                    Text(option.title).tag(Optional(index))
                }
            }
        } label: {
            Text(row.title)
            if let subtitle = row.subtitle { Text(subtitle) }
        }
    }
}
