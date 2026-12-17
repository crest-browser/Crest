import SwiftUI

/// A region's menu in the editor, which hides the region until the pointer
/// reaches its edge.
struct BrowserLayoutEditorRegionMenu: View {
    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let region: LayoutRegion

    // MARK: - Actions - Presentation

    var body: some View {
        Menu {
            Group {
                Toggle(
                    isOn: Binding(get: { region.autoHides }, set: { session.setAutoHides(region.edge, $0) })
                ) {
                    Label("Hide Until Pointed At", systemImage: "eye.slash")
                }
                // The window's buttons keep their bar on show.
                .disabled(!region.edge.isSide && BrowserLayoutPlan.startsWithWindowButtons(region.items))
            }
            .crestMenuActionLabelStyle()
        } label: {
            Label {
                Text(region.edge.title)
            } icon: {
                Image(systemName: region.autoHides ? "eye.slash" : region.edge.symbol)
            }
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
        }
        .menuStyle(.button)
        .menuIndicator(.visible)
        .buttonStyle(CrestChromeButtonStyle(controlSize: nil, showsRestingFill: true))
        .fixedSize()
    }
}
