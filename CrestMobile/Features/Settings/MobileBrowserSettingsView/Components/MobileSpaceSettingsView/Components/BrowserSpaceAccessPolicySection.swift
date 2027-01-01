import SwiftUI

struct BrowserSpaceAccessPolicySection: View {
    // MARK: - Variables

    let browser: BrowserStore
    let space: SpaceModel
    let spaceAccess: BrowserSpaceAccessController

    @State private var isUpdating = false

    // MARK: - Actions - Drawing

    var body: some View {
        if browser.family.workspace?.kind.locksSpaces == true {
            Section {
                Toggle(isOn: requiresAuthentication) {
                    Text(BrowserSpaceLockMethod.current.toggleTitle)
                }
                .disabled(isUpdating)
                .accessibilityIdentifier("private-space-toggle")

                if isUpdating {
                    HStack(spacing: CrestSpacing.small) {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityHidden(true)
                        Text("Updating Space protection…")
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Lock")
            } footer: {
                CrestFormFootnote("Locks again when Crest goes to the background.")
            }
        }
    }

    private var requiresAuthentication: Binding<Bool> {
        Binding {
            space.settings.requiresAuthentication
        } set: { isRequired in
            Task { await updateAccessPolicy(isRequired: isRequired) }
        }
    }

    // MARK: - Actions - Lock

    private func updateAccessPolicy(isRequired: Bool) async {
        isUpdating = true
        defer { isUpdating = false }

        await spaceAccess.updatePolicy(
            isRequired ? .deviceOwnerAuthentication : .open,
            matching: BrowserSpaceRuntimeAssignment(space: space),
            in: browser
        )
    }
}
