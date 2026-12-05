import SwiftUI

/// The sites whose tabs never sleep, each with a button to let it sleep
/// again, and the field that adds one. A site keeps its subdomains awake.
struct BrowserAwakeSitesSettingsSection: View {
    // MARK: - Variables

    @State private var newSite = ""

    private var preferences: BrowserAppPreferenceStore { .shared }

    var body: some View {
        Section {
            CrestFormRows(preferences.preferences.awakeSites, id: \.self) { site in
                row(site)
            }
            HStack(spacing: CrestSettingRowMetrics.controlSpacing) {
                TextField("Site", text: $newSite, prompt: Text("example.com"))
                    .labelsHidden()
                    .textContentType(.URL)
                    .autocorrectionDisabled()
                    #if os(iOS)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                    #endif
                    .onSubmit(addSite)
                    .accessibilityIdentifier("awake-site-address")
                Button("Add Site", action: addSite)
                    .disabled(newSite.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        } header: {
            Text("Never put these sites to sleep")
        }
    }

    // MARK: - Actions - Rows

    private func row(_ site: String) -> some View {
        HStack(spacing: CrestFormRowMetrics.contentSpacing) {
            Text(site)
                .lineLimit(1)
            Spacer(minLength: CrestSpacing.small)
            Button("Let \(site) Sleep", systemImage: "minus.circle") {
                preferences.keepSiteAwake(site, false)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle())
            .help("Let \(site) sleep")
        }
        .frame(minHeight: CrestFormRowMetrics.minimumHeight)
    }

    // MARK: - Mutators

    private func addSite() {
        guard !newSite.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        preferences.keepSiteAwake(newSite, true)
        newSite = ""
    }
}
