import Foundation

/// The rows of the Engines settings page that list themselves. Each website
/// rule is the person's own, so search finds it by its section.
extension BrowserSettingsRow {
    /// The card that makes one engine the default.
    static func engineChoice(_ engine: EngineKind) -> BrowserSettingsRow {
        BrowserSettingsRow(name: "engine-\(engine.name)", title: engine.title)
    }

    static let useRecommendedEngine = BrowserSettingsRow(name: "useRecommendedEngine", title: "Use Recommended")
    static let addWebsiteRule = BrowserSettingsRow(name: "addWebsiteRule", title: "Add Website Rule…")
}
