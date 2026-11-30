import Foundation

/// The sections of the Engines settings page.
///
/// The default engine and per-site engine rules.
extension BrowserSettingsSection {
    static let defaultEngine = BrowserSettingsSection(
        name: "defaultEngine", title: "Default engine",
        searchTerms: "Chromium WebKit hybrid default browser engine recommended",
        rows: engineChoiceRows + [.useRecommendedEngine])
    static let engineRules = BrowserSettingsSection(
        name: "engineRules", title: "Website rules",
        searchTerms: "websites rules site engine protected video DRM compatibility add website rule",
        rows: [.addWebsiteRule])

    // MARK: - Platform rows

    /// An engine card for each engine the Mac offers; other systems have
    /// one engine and no Engines page.
    private static var engineChoiceRows: [BrowserSettingsRow] {
        #if os(macOS)
            BrowserEngineOption.all.map { .engineChoice($0.engine) }
        #else
            []
        #endif
    }
}
