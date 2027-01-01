import SwiftUI

/// The Spaces the browser will have once setup finishes, the ones it has and
/// the ones setup brings or makes, each opening its own page: every Space
/// with its Sub-Spaces indented under it and a row to add one, then a new
/// Space. A Space's menu moves it up or down among the Spaces, or takes out
/// one setup made.
struct BrowserSetupSpacesPage: View {
    // MARK: - Variables

    let setup: BrowserManualSetupModel
    let open: (UUID) -> Void
    @State private var list: CoreLiveAnswer<SetupSpaceListAnswer>

    // MARK: - Initializers

    init(browser: BrowserStore, setup: BrowserManualSetupModel, open: @escaping (UUID) -> Void) {
        self.setup = setup
        self.open = open
        _list = State(
            initialValue: CoreLiveAnswer(
                core: setup.core, question: SetupSpaceList(workspaceID: browser.family.workspaceID)))
    }

    // MARK: - Actions - Drawing

    var body: some View {
        Form {
            Section {
                ForEach(list.content?.groups ?? [], id: \.primary.spaceID) { group in
                    row(BrowserSpaceIdentity(draft: group.primary), isSubSpace: false)
                    ForEach(group.members, id: \.spaceID) { member in
                        row(BrowserSpaceIdentity(draft: member), isSubSpace: true)
                    }
                    if setup.space(group.primary.spaceID) != nil {
                        Button {
                            if let added = setup.addSubSpace(to: group.primary.spaceID) { open(added) }
                        } label: {
                            Label("Add Sub-Space", systemImage: "plus")
                        }
                        .buttonStyle(.crestTertiary)
                        .padding(.leading, BrowserSidebarMetrics.subSpaceIndent)
                        .accessibilityLabel(Text("Add a Sub-Space to \(group.primary.shownName)"))
                        .accessibilityIdentifier("setup-add-sub-space")
                    }
                }
            } header: {
                BrowserSetupPageHeading("Spaces")
            } footer: {
                Text("A Sub-Space shares its Space’s sign-ins and history, with tabs and a look of its own.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .browserSetupRaisedRows()
            Section {
                Button("New Space", systemImage: "plus") {
                    if let added = setup.addSpace() { open(added) }
                }
                .buttonStyle(.crestTertiary)
                .accessibilityIdentifier("setup-add-space")
            }
            .browserSetupRaisedRows()
            if let message = setup.errorMessage {
                Section {
                    Text(message).foregroundStyle(CrestColor.danger)
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }

    /// A Space's row, opening its page; a Sub-Space's sits indented under its
    /// Space, joined to it by a turn.
    private func row(_ space: BrowserSpaceIdentity, isSubSpace: Bool) -> some View {
        Button {
            open(space.id)
        } label: {
            HStack(spacing: CrestSpacing.medium) {
                if isSubSpace {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .flipsForRightToLeftLayoutDirection(true)
                        .accessibilityHidden(true)
                }
                BrowserSpaceIdentityIcon(
                    identity: space,
                    size: isSubSpace ? BrowserSetupSpacesPageMetrics.subSpaceIcon : BrowserSetupSpacesPageMetrics.icon)
                Text(space.name)
                    .font(.body.weight(isSubSpace ? .medium : .semibold))
                if list.content?.incoming.contains(space.id) == true {
                    Text("New")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: CrestSpacing.small)
                CrestFormDisclosureChevron()
            }
            .padding(.leading, isSubSpace ? BrowserSidebarMetrics.subSpaceIndent - CrestSpacing.large : 0)
            .contentShape(.rect)
        }
        .buttonStyle(.crestFormRow)
        .accessibilityLabel(isSubSpace ? Text("\(space.name), Sub-Space") : Text(space.name))
        .contextMenu {
            CoreMenuAnswerRows(
                core: setup.core, question: setup.menu(of: space.id), choose: { setup.core.choose($0) })
        }
    }
}

enum BrowserSetupSpacesPageMetrics {
    static let icon: CGFloat = 26
    static let subSpaceIcon: CGFloat = 22
}
