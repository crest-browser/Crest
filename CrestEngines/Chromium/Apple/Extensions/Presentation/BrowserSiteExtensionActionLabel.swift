import SwiftUI

struct BrowserSiteExtensionActionLabel: View {
    let action: BrowserExtensionActionPresentation

    @Environment(\.siteControlsMetrics) private var metrics

    var body: some View {
        BrowserExtensionActionArtwork(
            action: action,
            glyphSize: BrowserSiteControlMetrics.extensionGlyphSize
        )
        .frame(maxWidth: .infinity)
        .frame(height: metrics.extensionTileHeight)
        .contentShape(.rect)
    }
}
