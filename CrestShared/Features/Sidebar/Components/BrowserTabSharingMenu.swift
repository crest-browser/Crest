import SwiftUI

/// The offer to make the Space's running share capture this tab instead,
/// appended to the tab's menu, so a keyboard or VoiceOver reader reaches the
/// action without a pointer. It acts with the offer the row was drawn from, as
/// the row's control does, and is absent when that offer does not name this tab
/// or the menu covers a multi-selection, which switches one tab only.
struct BrowserTabSharingMenu: View {
    // MARK: - Variables

    let tab: TabStateModel
    let context: BrowserSidebarListContext

    // MARK: - Actions - Presentation

    var body: some View {
        if context.offersTabSharing(tab.id) {
            Divider()

            Button {
                context.shareThisTab(tab.id)
            } label: {
                Label {
                    Text(BrowserTabShareEmblem.title)
                } icon: {
                    BrowserTabSharingMenuIcon()
                }
            }
        }
    }
}

/// The emblem as a menu draws it. macOS renders a menu's glyph as a template,
/// so the butter badge is drawn once and handed over as artwork, as a folder's
/// menu icon is.
private struct BrowserTabSharingMenuIcon: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let emblem = BrowserTabShareEmblem()
        if let artwork = artwork(of: emblem) {
            artwork.renderingMode(.original)
        } else {
            Image(systemName: "arrow.up.square")
        }
    }

    private func artwork(of content: some View) -> Image? {
        let renderer = ImageRenderer(content: content)
        renderer.scale = displayScale
        guard let image = renderer.cgImage else { return nil }
        return Image(decorative: image, scale: displayScale)
    }
}
