import SwiftUI

/// The actions in the editor's tray, by section: those a search finds of the
/// ones a pop-up lists, each section's title staying in view while its tiles
/// scroll under it. Only the tiles in view are made.
struct BrowserLayoutEditorActions: View {
    // MARK: - Static Variables

    /// How wide the search stands.
    private static let searchWidth: CGFloat = 220
    /// How tall the room of a search that finds nothing stands.
    private static let emptyHeight: CGFloat = 48

    // MARK: - Variables

    @Bindable var session: BrowserLayoutEditorSession
    let editor: BrowserLayoutEditorContext?
    /// How many tiles stand across, and the room between them.
    let columns: Int
    let spacing: CGFloat

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(alignment: .leading, spacing: CrestSpacing.small + 2) {
            HStack(spacing: CrestSpacing.medium) {
                Text("Actions").crestCapsLabel()
                Spacer(minLength: 0)
                shelfPicker
                CrestSearchField("Search Actions", text: $session.actionSearch)
                    .frame(maxWidth: Self.searchWidth)
            }
            let sections = session.actionShelf.lists(session.actions(matching: session.actionSearch))
            if sections.isEmpty {
                Text("No Actions Found")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: Self.emptyHeight)
            } else {
                tiles(sections)
            }
        }
    }

    /// All Actions, those in this layout, or one section's.
    private var shelfPicker: some View {
        Picker("Show", selection: $session.actionShelf) {
            shelfRow(.all)
            shelfRow(.placed)
            Divider()
            ForEach(session.actions(matching: "").map(\.section)) { shelfRow(.section($0)) }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .fixedSize()
    }

    private func shelfRow(_ shelf: BrowserLayoutActionShelf) -> some View {
        Label(String(localized: shelf.title), systemImage: shelf.symbol).tag(shelf)
    }

    private func tiles(_ sections: [LayoutActionSection]) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: columns),
            alignment: .leading, spacing: spacing, pinnedViews: .sectionHeaders
        ) {
            ForEach(sections, id: \.section) { section in
                Section {
                    ForEach(section.actions, id: \.command) { offer in
                        BrowserLayoutEditorActionTile(offer: offer, session: session, editor: editor)
                    }
                } header: {
                    title(of: section.section)
                }
            }
        }
    }

    /// A section's title, on a plate the tiles scroll under.
    private func title(of section: CommandSection) -> some View {
        Text(section.title)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, CrestSpacing.small)
            .padding(.vertical, CrestSpacing.extraSmall)
            .background {
                Capsule()
                    .fill(CrestBrandTheme.flyout)
                    .overlay { Capsule().strokeBorder(CrestColor.subtleBorder, lineWidth: CrestLayout.hairline) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}
