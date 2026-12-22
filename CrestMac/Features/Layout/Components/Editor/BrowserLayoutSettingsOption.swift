import SwiftUI

/// A switch in the editor's settings column, with its name and, under it,
/// what it does.
struct BrowserLayoutSettingsOption: View {
    // MARK: - Variables

    let title: LocalizedStringResource
    let note: LocalizedStringResource
    let isOn: Binding<Bool>

    // MARK: - Actions - Presentation

    var body: some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.semibold)
                Text(note)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
    }
}
