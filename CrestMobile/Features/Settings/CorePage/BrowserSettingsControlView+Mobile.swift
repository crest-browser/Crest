import SwiftUI

extension BrowserSettingsControlView {
    // MARK: - Actions - Drawing

    @ViewBuilder
    func settingsMenuControl(_ value: SettingsMenuControl) -> some View {
        if row.style.isSpaceChoice, let dismissKeyboard = surfaces.dismissKeyboard,
            let selected = value.options.first(where: \.isSelected),
            let identifier = row.item.accessibilityIdentifier
        {
            BrowserSpaceBrowsingPreferencePicker(
                title: LocalizedStringKey(row.title), options: value.options, selected: selected,
                accessibilityIdentifier: identifier, dismissKeyboard: dismissKeyboard, commit: presenter.commit)
        } else if row.style.showsReset {
            CrestSettingRow(LocalizedStringKey(row.title), setting: resettable) {
                picker(value.options)
                    .labelsHidden()
                    .fixedSize()
                    .crestAccessibilityIdentifier(row.item.accessibilityIdentifier)
            }
        } else {
            picker(value.options)
        }
    }

    @ViewBuilder
    func optionLabel(_ option: SettingsOption) -> some View {
        if let provider = option.provider {
            BrowserSearchProviderIdentityLabel(
                provider: provider,
                profileID: (surfaces.space ?? surfaces.browser?.shownSpace)?.profileID,
                title: option.title)
        } else if let icon = option.icon {
            icon.drawn(by: BrowserSettingsOptionLabel(title: option.title))
        } else {
            Text(option.title)
        }
    }

    @ViewBuilder
    func settingsActionControl(_ value: SettingsActionControl) -> some View {
        if row.item == .archiveCurrentTabsNow,
            let browser = surfaces.browser, browser.isTemporaryWorkspace, let space = surfaces.space
        {
            Button(value.title) { browser.cleanupCurrentTabs(in: space.id) }
        } else {
            Button(role: value.isDestructive ? .destructive : nil) {
                presenter.commit(value.action)
            } label: {
                if let symbol = value.symbol {
                    Label(value.title, systemImage: symbol)
                } else {
                    Text(value.title)
                }
            }
        }
    }

    @ViewBuilder
    func settingsLinkControl(_ value: SettingsLinkControl) -> some View {
        if case .settingsImmediateCommit(let request) = value.open, let link = request.intent as? OpenSupportLink {
            BrowserAboutSettingsPane.SupportLinkRow(link: link.link, title: row.title)
        } else {
            Button(row.title) { presenter.commit(value.open) }
        }
    }
}
