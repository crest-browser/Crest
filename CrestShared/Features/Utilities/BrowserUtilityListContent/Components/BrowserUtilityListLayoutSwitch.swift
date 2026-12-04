import SwiftUI

/// The control at the end of the Library's search that switches it between
/// its rows and its tiles. It shows the layout it leads to, drawn as the
/// address field's own trailing controls are.
struct BrowserUtilityListLayoutSwitch: View {
    // MARK: - Variables

    @Binding var layout: BrowserUtilityListLayout

    var body: some View {
        let next = layout.other
        let metrics = BrowserTabTrailingControlMetrics.pointer
        Button {
            layout = next
        } label: {
            Image(systemName: next.systemImage)
                .font(.system(size: metrics.glyphSize, weight: .medium))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: metrics.controlSize.height, height: metrics.controlSize.height)
                .contentShape(.rect)
        }
        .buttonStyle(CrestChromeButtonStyle(controlSize: metrics.controlSize))
        .foregroundStyle(.secondary)
        .help(Text(next.showTitle))
        .accessibilityLabel(Text(next.showTitle))
        .accessibilityIdentifier("library-layout-switch")
    }
}
