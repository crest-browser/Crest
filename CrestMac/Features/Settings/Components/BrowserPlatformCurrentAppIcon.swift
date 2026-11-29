import SwiftUI

/// Uses the same selected palette and system appearance as the Dock icon.
struct BrowserPlatformCurrentAppIcon: View {
    @AppStorage(BrowserMacAppIconAssets.preferenceKey, store: BrowserMacDockTile.shared.defaults)
    private var selectedName = ""
    /// The custom icon's colors, which redraw it when they change.
    @AppStorage(BrowserMacCustomAppIcon.preferenceKey, store: BrowserMacDockTile.shared.defaults)
    private var storedCustomIcon: Data?
    /// Whether every icon keeps to one appearance, which redraws it too.
    @AppStorage(BrowserMacAppIconAssets.appearancePreferenceKey, store: BrowserMacDockTile.shared.defaults)
    private var appearanceName = BrowserAppearanceMode.standard.name
    @State private var appearanceRevision = 0
    @State private var appearanceObserver: BrowserMacAppIconAppearanceObserver?

    var body: some View {
        Image(
            nsImage: BrowserMacAppIconAssets.image(
                named: selectedName, in: .main, defaults: BrowserMacDockTile.shared.defaults)
                ?? NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
        )
        .resizable()
        .interpolation(.high)
        .scaledToFit()
        .id(appearanceRevision)
        .id(storedCustomIcon)
        .id(appearanceName)
        .onAppear {
            appearanceObserver = BrowserMacAppIconAppearanceObserver { appearanceRevision += 1 }
        }
        .onDisappear {
            appearanceObserver?.stop()
            appearanceObserver = nil
        }
    }
}
