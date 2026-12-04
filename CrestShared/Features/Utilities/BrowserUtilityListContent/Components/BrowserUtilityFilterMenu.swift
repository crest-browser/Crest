import SwiftUI

struct BrowserUtilityFilterMenu: View {
    let surface: BrowserUtilitySurface
    @Binding var filter: BrowserUtilityListFilter
    var clearHistory: (() -> Void)?
    /// The height of the row the menu's glyph stands in.
    var height: CGFloat = BrowserChromeLayout.addressHeight
    /// The square of a chrome control the menu is drawn as, the address
    /// field's own trailing controls are, or nil for a bare glyph.
    var controlSize: CGSize? = nil

    var body: some View {
        if let controlSize {
            menu
                .menuStyle(.button)
                .buttonStyle(CrestChromeButtonStyle(controlSize: controlSize))
        } else {
            menu.modifier(BrowserPlatformUtilityFilterMenuStyle())
        }
    }

    private var menu: some View {
        Menu {
            Group {
                // The filters stand in the menu itself, under a heading,
                // rather than in a submenu of their own.
                Picker(selection: $filter) {
                    ForEach(surface.filters) { option in
                        Label(option.title, systemImage: option.systemImage)
                            .tag(option)
                    }
                } label: {
                    Text("Show")
                }
                .pickerStyle(.inline)

                if let clearHistory, surface.clearsHistory {
                    Divider()
                    Button(
                        "Clear History",
                        systemImage: "trash",
                        role: .destructive
                    ) {
                        clearHistory()
                    }
                }
            }
            .crestMenuActionLabelStyle()
        } label: {
            label
        }
        .crestMenuActionLabelStyle()
        .menuIndicator(.hidden)
        .help(Text(surface.filterLabel))
        .accessibilityLabel(Text(surface.filterLabel))
        .accessibilityValue(Text(filter.normalized(for: surface).title))
        .accessibilityIdentifier("utility-filter-button")
    }

    @ViewBuilder
    private var label: some View {
        let glyph = Image(systemName: "line.3.horizontal.decrease")
            // A list that is filtered says so in the label's color.
            .foregroundStyle(isFiltered ? AnyShapeStyle(CrestBrandTheme.label) : AnyShapeStyle(.secondary))
        if let controlSize {
            glyph
                .font(.system(size: BrowserTabTrailingControlMetrics.pointer.glyphSize, weight: .medium))
                .frame(width: controlSize.width, height: controlSize.height)
                .contentShape(.rect)
        } else {
            glyph
                .frame(width: BrowserUtilitySwitcherLayout.buttonSize, height: height)
                .contentShape(.rect)
        }
    }

    /// Whether the list shows less than everything.
    private var isFiltered: Bool {
        filter.normalized(for: surface) != .all
    }
}

#if DEBUG
    #Preview("History filters") {
        @Previewable @State var filter: BrowserUtilityListFilter = .all
        BrowserUtilityFilterMenu(surface: .history, filter: $filter, clearHistory: {}).padding()
    }
#endif
