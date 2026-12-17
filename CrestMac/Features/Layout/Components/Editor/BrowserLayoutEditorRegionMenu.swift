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
            Image(systemName: region.autoHides ? "eye.slash" : "ellipsis")
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 24, height: 24)
        }
        .help(Text(region.edge.title))
        .accessibilityLabel(Text(region.edge.title))
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(CrestChromeButtonStyle(controlSize: CGSize(width: 24, height: 24), showsRestingFill: true))
        .background { CrestSurfaceLayer(shape: Circle()) }
        .clipShape(Circle())
        .crestElevation(.control)
        .fixedSize()
    }
}
