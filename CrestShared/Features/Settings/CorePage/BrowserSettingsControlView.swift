import SwiftUI

struct BrowserSettingsControlView: View {
    // MARK: - Variables

    let row: SettingsRow
    let presenter: BrowserSettingsPagePresenter
    let surfaces: BrowserSettingsSurfaceViews
    let openDestination: (SettingsDestination) -> Void
    let openSpace: (UUID, SettingsSpaceTab) -> Void

    // MARK: - Actions - Drawing

    var body: some View {
        row.control.visit(with: self)
            .crestAccessibilityIdentifier(row.item.accessibilityIdentifier)
            .disabled(!row.isEnabled)
    }
}

extension BrowserSettingsControlView: SettingsControlVisitor {
    func settingsSwitchControl(_ value: SettingsSwitchControl) -> AnyView {
        let binding =
            surfaces.legacyAppearanceBinding(row.item)
            ?? Binding(
                get: { value.isOn },
                set: { _ in presenter.commit(value.toggle) }
            )
        return AnyView(
            Toggle(isOn: binding) {
                Text(row.title)
                if let subtitle = row.subtitle { Text(subtitle) }
            }
        )
    }

    func settingsMenuControl(_ value: SettingsMenuControl) -> AnyView {
        AnyView(picker(value.options))
    }

    func settingsSegmentedControl(_ value: SettingsSegmentedControl) -> AnyView {
        AnyView(picker(value.options).pickerStyle(.segmented))
    }

    func settingsNumberControl(_ value: SettingsNumberControl) -> AnyView {
        AnyView(BrowserSettingsNumberView(row: row, number: value, presenter: presenter))
    }

    func settingsActionControl(_ value: SettingsActionControl) -> AnyView {
        AnyView(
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
            Button(row.title) { openDestination(value.destination) }
        )
    }

    func settingsLinkControl(_ value: SettingsLinkControl) -> AnyView {
        AnyView(Button(row.title) { presenter.commit(value.open) })
    }

    func settingsSpaceLinksControl(_ value: SettingsSpaceLinksControl) -> AnyView {
        AnyView(
            ForEach(value.links, id: \.spaceID) { link in
                Button {
                    openSpace(link.spaceID, link.tab)
                } label: {
                    link.crest.visit(with: BrowserSettingsOptionLabel(title: link.name))
                }
                .accessibilityIdentifier(link.accessibilityIdentifier)
            }
        )
    }

    func settingsSurfaceControl(_ value: SettingsSurfaceControl) -> AnyView {
        value.surface.visit(with: surfaces)
    }

    private func picker(_ options: [SettingsOption]) -> some View {
        Picker(
            selection: Binding(
                get: { options.firstIndex(where: \.isSelected) },
                set: { index in
                    guard let index, options.indices.contains(index) else { return }
                    presenter.commit(options[index].select)
                }
            )
        ) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                if let icon = option.icon {
                    icon.visit(with: BrowserSettingsOptionLabel(title: option.title))
                        .tag(Optional(index))
                } else {
                    Text(option.title).tag(Optional(index))
                }
            }
        } label: {
            Text(row.title)
        }
    }
}
