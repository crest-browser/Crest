import SwiftUI

/// What the chosen browser brings: each of its Spaces as it comes in, new,
/// joining the Space of the same name, or as a Sub-Space where it shared a
/// profile, and whether its passwords and extensions come too. Everything
/// comes in as it is; choosing a Space shows it in the preview.
struct BrowserSetupSourcePage: View {
    // MARK: - Variables

    let flow: BrowserOnboardingFlow
    @Binding var shownSpaceID: UUID?
    @State private var list: CoreLiveAnswer<SetupImportListAnswer>

    // MARK: - Initializers

    init(flow: BrowserOnboardingFlow, shownSpaceID: Binding<UUID?>) {
        self.flow = flow
        _shownSpaceID = shownSpaceID
        _list = State(
            initialValue: CoreLiveAnswer(
                core: flow.browser.core, question: SetupImportList(workspaceID: flow.browser.family.workspaceID)))
    }

    // MARK: - Actions - Drawing

    var body: some View {
        let summary = list.content
        Form {
            Section {
                ForEach(summary?.rows ?? []) { review in
                    row(review)
                }
            } header: {
                BrowserSetupPageHeading(verbatim: flow.chosenSource?.title ?? flow.review?.title ?? "")
            }
            .browserSetupRaisedRows()
            Section {
                if let summary, summary.passwordCount > 0 {
                    Toggle(isOn: Binding(get: { summary.includesPasswords }, set: flow.setPasswordsIncluded)) {
                        LabeledContent("Passwords", value: "\(summary.passwordCount)")
                    }
                    .accessibilityIdentifier("setup-import-passwords")
                }
                if let summary, summary.extensionCount > 0 {
                    Toggle(isOn: Binding(get: { summary.includesExtensions }, set: flow.setExtensionsIncluded)) {
                        LabeledContent("Extensions", value: "\(summary.extensionCount)")
                    }
                    .accessibilityIdentifier("setup-import-extensions")
                }
            } footer: {
                if let summary, summary.includesPasswords, summary.insecurePasswordCount > 0 {
                    Text("Passwords for sites without HTTPS come in, but Crest won’t fill them in.")
                }
            }
            .browserSetupRaisedRows()
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }

    private func row(_ review: SetupImportRow) -> some View {
        let shownID = review.destinationID ?? review.id
        return Button {
            shownSpaceID = shownID
        } label: {
            HStack(spacing: CrestSpacing.medium) {
                if let space = flow.setupPreview?.space(id: shownID) {
                    BrowserSpaceSymbolArtwork(space: space, size: 26, lockSize: 7)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(review.name)
                        .font(.body.weight(.semibold))
                    Text(detail(review))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: CrestSpacing.small)
                if shownSpaceID == shownID {
                    Image(systemName: "eye.fill")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.crestFormRow)
        .accessibilityAddTraits(shownSpaceID == shownID ? .isSelected : [])
    }

    private func detail(_ review: SetupImportRow) -> String {
        let tabs = review.tabCount
        guard let name = review.relatedSpace else { return String(localized: "New Space · \(tabs) tabs") }
        return review.detail == .importJoinsSpace
            ? String(localized: "Joins your \(name) · \(tabs) tabs")
            : String(localized: "Sub-Space of \(name) · \(tabs) tabs")
    }
}
