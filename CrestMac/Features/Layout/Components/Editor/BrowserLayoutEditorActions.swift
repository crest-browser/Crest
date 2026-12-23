import SwiftUI

/// The actions in the editor's tray, by section: those a search finds of the
/// ones a pop-up lists, each section's title staying in view while its tiles
/// fade as they reach it. Only the tiles in view are made.
struct BrowserLayoutEditorActions: View {
    // MARK: - Static Variables

    /// How wide the search stands.
    private static let searchWidth: CGFloat = 220
    /// How tall the room of a search that finds nothing stands.
    private static let emptyHeight: CGFloat = 48

    /// How tall the strip a section's title stands in is, the title at its foot.
    private nonisolated static let titleHeight: CGFloat = 28
    /// How far a tile scrolls into that strip before it is out of sight.
    private nonisolated static let titleFade: CGFloat = 12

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
        // As tall and as round as the search beside it.
        .controlSize(.large)
        .buttonBorderShape(.roundedRectangle(radius: CrestFieldMetrics.cornerRadius))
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
                            .visualEffect { tile, geometry in
                                tile.opacity(Self.clearance(ofTileAt: geometry.frame(in: .scrollView).minY))
                            }
                    }
                } header: {
                    title(of: section.section)
                }
            }
        }
    }

    /// How much of a tile shows with its top `top` down the scrolling place:
    /// all of it below the strip its section's title stays in, and none once
    /// it reaches the title.
    private nonisolated static func clearance(ofTileAt top: CGFloat) -> Double {
        min(1, max(0, (top - titleHeight + titleFade) / titleFade))
    }

    /// A section's title, as the components' groups have theirs. Its strip is
    /// empty canvas, so a press there never reaches a tile that faded under it.
    private func title(of section: CommandSection) -> some View {
        Text(section.title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: Self.titleHeight, alignment: .bottomLeading)
            .accessibilityAddTraits(.isHeader)
            .background { BrowserLayoutEditorEmptyCanvas(session: session) }
    }
}
