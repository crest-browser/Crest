import Observation
import WebKit

extension BackgroundPageActivity {
    /// The activity as WebKit schedules a page out of sight.
    fileprivate var webKitValue: WKPreferences.InactiveSchedulingPolicy {
        self == .throttle ? .throttle : .suspend
    }
}

@MainActor
@Observable
final class BrowserWebKitFeatureFlagStore {
    // MARK: - Static Variables

    nonisolated static let preferPageRenderingUpdatesNear60FPSKey =
        "PreferPageRenderingUpdatesNear60FPSEnabled"

    private static var launch: (core: CrestCore, isolated: Bool)?
    private static var configured: BrowserWebKitFeatureFlagStore?

    /// Resolve the WebKit registry only for a WebKit page or its editor.
    static var active: BrowserWebKitFeatureFlagStore {
        if let configured { return configured }
        let store = BrowserWebKitFeatureFlagStore(
            registry: BrowserWebKitFeatureFlagRegistry(),
            persistence: launch?.isolated == false
                ? UserDefaultsBrowserWebKitFeatureFlagPersistence()
                : InMemoryBrowserWebKitFeatureFlagPersistence(),
            core: launch?.core ?? CrestCore()
        )
        configured = store
        return store
    }

    // MARK: - Variables

    let registry: BrowserWebKitFeatureFlagRegistry
    private(set) var overrides: [String: BrowserWebKitFeatureFlagOverride]
    private(set) var requiresRestart = false

    @ObservationIgnored
    private let persistence: any BrowserWebKitFeatureFlagPersisting
    /// The core whose device store keeps what a page out of sight keeps doing
    /// and whether pages may draw faster than 60 frames a second.
    @ObservationIgnored
    private let core: CrestCore

    /// What a page in a tab out of sight keeps doing, as the core keeps it.
    var backgroundActivity: BackgroundPageActivity {
        core.state.pagePreferences.backgroundActivity
    }

    /// Whether this device overrode a flag. The 60 frames a second flag is the
    /// page preference the core keeps, so it never counts.
    var hasOverrides: Bool {
        overrides.keys.contains { isChanged($0) }
    }

    /// How many of the flags WebKit offers this device overrode, leaving out
    /// the 60 frames a second flag.
    var activeOverrideCount: Int {
        overrides.keys.count { isChanged($0) && registry.contains($0) }
    }

    var canConfigureAllow120FPS: Bool {
        registry.contains(Self.preferPageRenderingUpdatesNear60FPSKey)
    }

    /// Whether pages may draw faster than 60 frames a second, as the core
    /// keeps it, which the store applies as WebKit's 60 frames a second flag.
    var allows120FPS: Bool {
        get { core.state.pagePreferences.allowsHighFrameRate }
        set {
            guard canConfigureAllow120FPS, newValue != allows120FPS else { return }
            do {
                try core.send(SetHighFrameRate(allowed: newValue))
                performancePreferencesChanged()
            } catch { return }
        }
    }

    // MARK: - Initializers

    init(
        registry: BrowserWebKitFeatureFlagRegistry,
        persistence: any BrowserWebKitFeatureFlagPersisting,
        core: CrestCore
    ) {
        self.registry = registry
        self.persistence = persistence
        self.core = core
        overrides = persistence.load()
        applyFrameRate()
    }

    static func configureForLaunch(usesIsolatedLaunch: Bool, core: CrestCore) {
        launch = (core, usesIsolatedLaunch)
        configured = nil
    }

    // MARK: - Actions - Preferences

    func isChanged(_ key: String) -> Bool {
        key != Self.preferPageRenderingUpdatesNear60FPSKey && overrides[key] != nil
    }

    func setOverride(
        _ override: BrowserWebKitFeatureFlagOverride?,
        for flag: BrowserWebKitFeatureFlag
    ) {
        // The 60 frames a second flag is the page preference the core keeps.
        if flag.key == Self.preferPageRenderingUpdatesNear60FPSKey {
            allows120FPS = override == .disabled
            return
        }
        guard overrides[flag.key] != override else { return }
        overrides[flag.key] = override
        persistChange()
    }

    /// Drops every flag this device overrode, keeping the 60 frames a second
    /// flag the core's page preference sets.
    func resetAll() {
        guard hasOverrides else { return }
        overrides = overrides.filter { $0.key == Self.preferPageRenderingUpdatesNear60FPSKey }
        persistChange()
    }

    func apply(to preferences: WKPreferences) {
        preferences.inactiveSchedulingPolicy = backgroundActivity.webKitValue
        registry.apply(overrides, to: preferences)
    }

    /// Keeps the live WebKit override and restart notice in step with the core's preferences.
    func performancePreferencesChanged() {
        applyFrameRate()
        requiresRestart = true
    }

    private func applyFrameRate() {
        guard canConfigureAllow120FPS else { return }
        let key = Self.preferPageRenderingUpdatesNear60FPSKey
        let value: BrowserWebKitFeatureFlagOverride = allows120FPS ? .disabled : .enabled
        if overrides[key] != value { overrides[key] = value }
    }

    /// Saves the flags this device overrode, leaving out the 60 frames a
    /// second flag, which the core keeps as a page preference.
    private func persistChange() {
        persistence.save(overrides.filter { $0.key != Self.preferPageRenderingUpdatesNear60FPSKey })
        requiresRestart = true
    }
}
