import SwiftUI

struct BrowserSettingsCoreDestination: View {
    // MARK: - Variables

    let destination: BrowserSettingsDestination
    let browser: BrowserStore
    var surfaces = BrowserSettingsSurfaceViews()
    @Environment(\.deviceFolds) private var deviceFolds

    // MARK: - Actions - Drawing

    var body: some View {
        var surfaces = surfaces
        surfaces.browser = browser
        return BrowserSettingsCorePage(
            formDestination: destination,
            core: browser.core,
            question: SettingsPageContent(
                destination: destination, workspaceID: browser.family.workspaceID, systemFeatures: systemFeatures,
                windowID: browser.windowID, coversWindow: false
            ),
            surfaces: surfaces
        )
        // A page asks its question once, so learning that the device folds
        // asks again.
        .id(deviceFolds)
    }

    private var systemFeatures: [OperatingSystemFeature] {
        var features: [OperatingSystemFeature] = []
        if BrowserPageTranslation.canTranslateAutomatically { features.append(.automaticTranslation) }
        if deviceFolds { features.append(.foldingDisplay) }
        return features
    }
}

extension EnvironmentValues {
    /// Whether the device folds, and so has an outer display with settings of
    /// its own.
    @Entry var deviceFolds = false
}
