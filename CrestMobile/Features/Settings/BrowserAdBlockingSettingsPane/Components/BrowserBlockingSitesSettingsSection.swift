import SwiftUI

/// The sites where Crest blocks nothing, in every Space, each with a way to
/// block on it again. A site gets here from its page's menu. A long list
/// offers a field that finds a site, and makes only the rows on screen.
struct BrowserBlockingSitesSettingsSection: View {
    // MARK: - Variables

    let core: CrestCore

    @State private var query = ""

    var body: some View {
        let _ = core.state.blockingSites
        let sites = try? core.query(BlockingSiteSettings(search: query))
        Section {
            if sites?.isSearchable == true {
                CrestSearchField("Search Sites", text: $query)
                    .accessibilityIdentifier("ad-blocking-site-search")
            }
            if let sites {
                CrestFormRows(sites.matches, id: \.turnOn.origin) { site in
                    row(site)
                }
                if sites.matches.isEmpty {
                    note(sites.isSearchable ? "No Sites Found" : "None")
                }
            }
        } header: {
            Text("Sites with Blocking Off")
        } footer: {
            Text("Turn blocking off for a site from its page menu. Ad blocking settings stay on this device.")
        }
    }

    // MARK: - Actions - Rows

    private func row(_ site: BlockingSiteRow) -> some View {
        HStack(spacing: CrestFormRowMetrics.contentSpacing) {
            Text(site.name)
                .lineLimit(1)
            Spacer(minLength: CrestSpacing.small)
            Button("Turn On Blocking", systemImage: "shield") {
                _ = try? core.send(site.turnOn)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle())
            .accessibilityLabel("Turn on blocking for \(site.name)")
            .help("Turn on blocking for \(site.name)")
        }
        .frame(minHeight: CrestFormRowMetrics.minimumHeight)
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .foregroundStyle(CrestColor.textSecondary)
    }
}
