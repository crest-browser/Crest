import SwiftUI

/// The sections a person can reorder and the number of results each shows.
struct BrowserPaletteSectionsSettingsRows: View {
    let preferences: BrowserAppPreferenceStore

    /// Whether the rows are too narrow for a name beside its number.
    @State private var isNarrow = false

    var body: some View {
        let sections = preferences.palette.sources.filter { $0.source.isArranged }
        ForEach(sections.enumerated(), id: \.element.source) { index, choice in
            sectionRow(for: choice, index: index, count: sections.count)
        }
        .onMove { offsets, destination in
            guard offsets.count == 1, let from = offsets.first, sections.indices.contains(from) else { return }
            // SwiftUI counts the insertion point before removing the dragged row.
            move(sections[from].source, to: from < destination ? destination - 1 : destination)
        }
    }

    // MARK: - Sections

    private func sectionRow(for choice: PaletteSourceChoice, index: Int, count: Int) -> some View {
        let source = choice.source
        let offered = Binding(
            get: { choice.isEnabled },
            set: { isOn in
                preferences.send { SetPaletteSourceOffered(workspaceID: $0, source: source, isOffered: isOn) }
            }
        )
        let limit = Binding(
            get: { choice.limit ?? source.defaultLimit },
            set: { value in
                preferences.send { LimitPaletteSource(workspaceID: $0, source: source, limit: value) }
            }
        )
        let named =
            isNarrow
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: CrestSpacing.extraSmall))
            : AnyLayout(HStackLayout(spacing: CrestSpacing.small))
        return HStack(spacing: CrestSpacing.small) {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            named {
                Text(source.title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Picker("Results shown", selection: limit) {
                    ForEach(PalettePreferences.offeredLimits, id: \.self) { limit in
                        Text("Up to \(limit)").tag(limit)
                    }
                }
                .labelsHidden()
                .fixedSize()
                .disabled(!choice.isEnabled)
                .accessibilityIdentifier("palette-limit-\(source.name)")
            }
            Toggle(source.title, isOn: offered)
                .labelsHidden()
                .accessibilityIdentifier("palette-source-\(source.name)")
        }
        .onGeometryChange(for: Bool.self) {
            $0.size.width < BrowserPaletteSectionsMetrics.narrowRowWidth
        } action: {
            isNarrow = $0
        }
        .contentShape(.rect)
        .accessibilityActions {
            Button("Move Up") { move(source, to: index - 1) }
            Button("Move Down") { move(source, to: index + 1) }
        }
        .contextMenu {
            Group {
                Button("Move Up", systemImage: "arrow.up") { move(source, to: index - 1) }
                    .disabled(index == 0)
                Button("Move Down", systemImage: "arrow.down") { move(source, to: index + 1) }
                    .disabled(index == count - 1)
            }
            .crestMenuActionLabelStyle()
        }
    }

    private func move(_ source: PaletteSource, to index: Int) {
        preferences.send { MovePaletteSection(workspaceID: $0, source: source, index: index) }
    }
}

private enum BrowserPaletteSectionsMetrics {
    /// The narrowest row that has room for a name beside its controls.
    static let narrowRowWidth: CGFloat = 280
}
