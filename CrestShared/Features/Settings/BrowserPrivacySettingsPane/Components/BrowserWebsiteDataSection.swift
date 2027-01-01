import SwiftUI

/// The sites that keep data in a Space, with Remove for one and Remove All.
struct BrowserWebsiteDataSection: View {
    let list: BrowserSpaceBrowsingData

    @State private var query = ""
    @State private var confirmation: BrowserSettingsConfirmation?

    var body: some View {
        Section("Website data") {
            if let sites = list.sites {
                if sites.isEmpty, list.isComplete {
                    Text("No website data")
                        .foregroundStyle(.secondary)
                } else {
                    // Remove All also clears what an engine could not list.
                    if !sites.isEmpty {
                        CrestSearchField("Search Websites", text: $query)
                            .accessibilityIdentifier("website-data-search")
                        CrestFormRows(list.sites(matching: query), id: \.site) { site in
                            BrowserWebsiteDataRow(site: site, list: list) {
                                Task { await list.remove(site) }
                            }
                        }
                    }
                    HStack {
                        if list.removalFailed {
                            Label("Some data couldn’t be removed", systemImage: "exclamationmark.triangle")
                                .font(CrestTypography.metadata)
                                .foregroundStyle(CrestColor.textSecondary)
                        }
                        Spacer()
                        Button("Remove All…", role: .destructive) {
                            confirmation = BrowserSettingsConfirmation(list.removal(), clearing: list.removeAll)
                        }
                        .disabled(list.isRemoving)
                    }
                    .crestFormRowButtons()
                }
                if !list.isComplete {
                    Text("Some sites may be missing.")
                        .font(CrestTypography.metadata)
                        .foregroundStyle(CrestColor.textSecondary)
                }
            } else {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
            }
        }
        .task { await list.read() }
        .browserSettingsConfirmation($confirmation, titleVisibility: .visible)
    }
}
