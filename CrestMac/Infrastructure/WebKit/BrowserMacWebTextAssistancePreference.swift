import Foundation

/// Crest's process-wide preference for WebKit's macOS text checker.
///
/// WebKit snapshots these app-domain defaults the first time its text checker
/// is used. Configure them before creating a page so website editors receive
/// literal input. Explicit text replacements and continuous spell checking
/// remain user-controlled.
enum BrowserMacWebTextAssistancePreference {
    static let spellCheckingKey = "WebContinuousSpellCheckingEnabled"
    static let defaultIsSpellCheckingEnabled = false
    private static let textReplacementKey = "WebAutomaticTextReplacementEnabled"
    private static let textReplacementMigrationKey = "crest.text-replacement.follows-system.v1"

    static let disabledSmartTextKeys = [
        "WebAutomaticSpellingCorrectionEnabled",
        "WebGrammarCheckingEnabled",
        "WebSmartInsertDeleteEnabled",
        "WebSmartListsEnabled",
        BrowserAutomaticQuoteSubstitutionPreference.key,
        "WebAutomaticDashSubstitutionEnabled",
        "WebAutomaticLinkDetectionEnabled",
    ]

    /// WebKit's Spelling menu can change the stored value between launches.
    /// After launch, follow the core so any Settings host updates WebKit's next launch.
    @MainActor static func followSpelling(in browser: BrowserStore, defaults: UserDefaults = .standard) {
        let workspaceID = browser.family.workspaceID
        var enabled = defaults.bool(forKey: spellCheckingKey)
        if enabled != (browser.workspaceModel?.appPreferences ?? .default).checksSpelling {
            browser.sendAppPreferences(
                SetAppPreferenceSwitch(workspaceID: workspaceID, choice: .checksSpelling, isOn: enabled))
        }
        browser.core.follow(AppPreferencesChanged.self, owner: browser) { change in
            guard change.workspaceID == workspaceID, let next = change.preferences?.checksSpelling, next != enabled
            else { return }
            enabled = next
            defaults.set(next, forKey: spellCheckingKey)
        }
    }

    static func configure(defaults: UserDefaults = .standard) {
        // Older Crest launches forced this app override off. Remove that
        // legacy value once so WebKit can consult NSSpellChecker's system
        // preference, then preserve either choice made in WebKit's menu.
        if !defaults.bool(forKey: textReplacementMigrationKey) {
            if defaults.object(forKey: textReplacementKey) != nil, !defaults.bool(forKey: textReplacementKey) {
                defaults.removeObject(forKey: textReplacementKey)
            }
            defaults.set(true, forKey: textReplacementMigrationKey)
        }
        defaults.register(
            defaults: [spellCheckingKey: defaultIsSpellCheckingEnabled]
        )
        for key in disabledSmartTextKeys {
            defaults.set(false, forKey: key)
        }
    }
}
