import SwiftUI

struct BrowserSpaceBrowsingPreferencePicker: View {
    // MARK: - Variables

    let title: LocalizedStringKey
    let options: [SettingsOption]
    let selected: SettingsOption
    let accessibilityIdentifier: String
    let dismissKeyboard: @MainActor () -> Void
    let commit: @MainActor (SettingsCommit) -> Void

    @State private var dismissal: Task<Void, Never>?

    // MARK: - Actions - Drawing

    var body: some View {
        Menu {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                Button {
                    choose(option)
                } label: {
                    Label {
                        Text(option.title)
                    } icon: {
                        if option.isSelected { Image(systemName: "checkmark") }
                    }
                }
            }
            .crestMenuActionLabelStyle()
        } label: {
            HStack(spacing: 0) {
                Text(title).foregroundStyle(.primary)
                Spacer(minLength: CrestSpacing.large)
                HStack(spacing: CrestSpacing.small) {
                    Text(selected.title).foregroundStyle(.secondary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 5)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(selected.title)
        .accessibilityIdentifier(accessibilityIdentifier)
        .onDisappear { dismissal?.cancel() }
    }

    // MARK: - Actions - Selection

    private func choose(_ option: SettingsOption) {
        commit(option.select)
        dismissKeyboard()
        dismissal?.cancel()
        dismissal = Task { [dismissKeyboard] in
            try? await Task.sleep(for: .milliseconds(350))
            if !Task.isCancelled { dismissKeyboard() }
        }
    }
}
