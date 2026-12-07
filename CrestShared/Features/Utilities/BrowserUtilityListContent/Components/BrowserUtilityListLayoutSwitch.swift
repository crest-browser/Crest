import SwiftUI

/// The control that switches the Library between its rows and its tiles. It
/// shows the layout it leads to: at the end of a Space's search, drawn as the
/// address field's own trailing controls are; elsewhere, a bare glyph, as the
/// filter menu's beside it is.
struct BrowserUtilityListLayoutSwitch: View {
    // MARK: - Variables

    @Binding var layout: LibraryLayout
    /// The square of a chrome control the switch is drawn as, or nil for a
    /// bare glyph.
    var controlSize: CGSize? = nil
    /// The height of the row a bare glyph stands in.
    var height: CGFloat = BrowserChromeLayout.addressHeight

    var body: some View {
        let next = LibraryLayout.all.first { $0 != layout } ?? layout
        let button = Button {
            layout = next
        } label: {
            label(next)
        }
        .help(Text(next.showTitle))
        .accessibilityLabel(Text(next.showTitle))
        .accessibilityIdentifier("library-layout-switch")

        if let controlSize {
            button
                .buttonStyle(CrestChromeButtonStyle(controlSize: controlSize))
                .foregroundStyle(.secondary)
        } else {
            button.buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private func label(_ next: LibraryLayout) -> some View {
        let glyph = Image(systemName: next.symbol)
            .contentTransition(.symbolEffect(.replace))
        if let controlSize {
            glyph
                .font(.system(size: BrowserTabTrailingControlMetrics.pointer.glyphSize, weight: .medium))
                .frame(width: controlSize.height, height: controlSize.height)
                .contentShape(.rect)
        } else {
            glyph
                .frame(width: BrowserUtilitySwitcherLayout.buttonSize, height: height)
                .contentShape(.rect)
        }
    }
}
