import SwiftUI

extension BrowserEngineRegistration {
    /// The WebKit compositions contribute their settings pane here. Chromium
    /// supplies this method from its own engine composition.
    /// WebKit's private runtime feature registry is a Mac-only surface.
    @MainActor @ViewBuilder
    static func featureFlagsPane(space: SpaceModel?, browser: BrowserStore) -> some View {
        #if os(macOS)
            BrowserWebKitFeatureFlagSettingsPane(store: BrowserWebKitFeatureFlagStore.active, browser: browser)
        #endif
    }

    /// The operating-system features the flags page tells the core it
    /// offers, which Settings search tells it too.
    @MainActor
    static func featureFlagsSystemFeatures(browser: BrowserStore) -> [OperatingSystemFeature] {
        #if os(macOS)
            BrowserWebKitFeatureFlagStore.active.systemFeatures
        #else
            []
        #endif
    }
}
