import SwiftUI

/// The categories and range the person selects before the core asks what to clear.
struct BrowserClearBrowsingDataSection: View {
    let data: BrowserSpaceBrowsingData

    @State private var range = BrowsingDataRange.lastHour
    @State private var categories = Set(BrowsingDataCategory.all)
    @State private var confirmation: BrowserSettingsConfirmation?
    @State private var outcome: SettingsClearingOutcome?

    var body: some View {
        Section("Clear browsing data") {
            Picker("Time range", selection: $range) {
                ForEach(BrowsingDataRange.all, id: \.self) { range in
                    Text(range.title).tag(range)
                }
            }
            ForEach(BrowsingDataCategory.all, id: \.self) { category in
                Toggle(isOn: chosen(category)) {
                    Text(category.title)
                    if let detail = category.detail {
                        Text(detail)
                    }
                }
            }
            HStack {
                Label((outcome ?? .cleared).text, systemImage: (outcome ?? .cleared).symbol)
                    .font(CrestTypography.metadata)
                    .foregroundStyle(CrestColor.textSecondary)
                    .opacity(outcome == nil ? 0 : 1)
                    .accessibilityHidden(outcome == nil)
                Spacer()
                Button("Clear…", role: .destructive) {
                    let change = data.clearing(range: range, categories: categories)
                    confirmation = BrowserSettingsConfirmation(change) { request in
                        guard let cleared = await data.clear(request) else { return }
                        outcome = SettingsClearingOutcome.all.first { $0.isComplete == cleared }
                    }
                }
                .disabled(categories.isEmpty || data.isRemoving)
            }
            .crestFormRowButtons()
        }
        .browserSettingsConfirmation($confirmation, titleVisibility: .visible)
        .onChange(of: range) { outcome = nil }
        .onChange(of: categories) { outcome = nil }
    }

    private func chosen(_ category: BrowsingDataCategory) -> Binding<Bool> {
        Binding {
            categories.contains(category)
        } set: { isOn in
            if isOn { categories.insert(category) } else { categories.remove(category) }
        }
    }
}
