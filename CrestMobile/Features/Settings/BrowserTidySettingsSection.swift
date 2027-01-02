import SwiftUI

/// Whether the sidebar offers Tidy, which sorts open tabs into Groups by
/// topic on this device. Off by default, and can't be turned on where Apple
/// Intelligence is unavailable, though it can always be turned off, which
/// deletes its word list.
struct BrowserTidySettingsSection: View {
    @Bindable var tidying = TabTidying.shared

    var body: some View {
        Section {
            // Bound through Tidy, which stops its work the moment it is
            // turned off.
            Toggle("Offer Tidy for open tabs", isOn: $tidying.isOn)
                .disabled(!tidying.canToggle)
                .accessibilityIdentifier("offer-tab-tidying-toggle")
        } header: {
            Text("Tidy")
        } footer: {
            Text(tidying.settingsFootnote).crestFormFootnote()
        }
    }
}
