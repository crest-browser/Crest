import Foundation
import Observation

/// Reads the persistent workspace's accepted preferences. Before binding,
/// edits stay local to this store.
@Observable
@MainActor
final class BrowserAppPreferenceStore {
    // MARK: - Static Variables

    static let shared = BrowserAppPreferenceStore()

    // MARK: - Variables

    private var browser: BrowserStore?
    /// The unbound record, and the bound fallback, the documented defaults,
    /// while the session has no record because the legacy import could not
    /// commit.
    private var detached: AppPreferences

    var workspaceID: UUID? { browser?.family.workspaceID }

    var preferences: AppPreferences {
        browser?.workspaceModel?.appPreferences ?? detached
    }

    var offersTranslation: Bool {
        get { preferences.offersTranslation }
        set { set(.offersTranslation, to: newValue, detached: \.offersTranslation) }
    }

    var automaticallyTranslates: Bool {
        get { preferences.automaticallyTranslates }
        set { set(.automaticallyTranslates, to: newValue, detached: \.automaticallyTranslates) }
    }

    /// Whether automatic Picture in Picture also floats a video playing
    /// without sound.
    var floatsMutedVideo: Bool { preferences.floatsMutedVideo }

    var redocksVideoOnFocus: Bool { preferences.redocksVideoOnFocus }

    /// Whether closing the Picture in Picture window pauses the video instead
    /// of leaving it playing in its tab.
    var pausesVideoOnPictureInPictureClose: Bool { preferences.pausesVideoOnPictureInPictureClose }

    var returnsToSavedURLOnFaviconClick: Bool { preferences.savedTabFaviconReturnsToSavedURL }

    /// Whether a saved tab stays as it is once its page is unloaded. Off,
    /// its row offers to delete it once it is unloaded.
    var unloadedSavedTabsStay: Bool { preferences.unloadedSavedTabsStay }

    var splitFocusFollowsMouse: Bool { preferences.splitFocusFollowsMouse }

    var automaticallyShowsDeveloperToolbar: Bool { preferences.automaticallyShowsDeveloperToolbar }

    /// The sites the person names as their own development work.
    var developmentHosts: [String] { preferences.developmentHosts ?? [] }

    /// Whether holding a Most Recent Tab shortcut shows the recent tabs, on
    /// the Mac; off, the shortcut jumps at once.
    var showsRecentTabs: Bool { preferences.showsRecentTabs }

    /// Whether the sidebar offers Tidy for open tabs. Off until the person
    /// turns it on.
    var offersTabTidying: Bool {
        get { preferences.offersTabTidying }
        set { set(.offersTabTidying, to: newValue, detached: \.offersTabTidying) }
    }

    /// How the command palette ranks and arranges what it offers.
    var palette: PalettePreferences { preferences.palette }

    // MARK: - Initializers

    init(preferences: AppPreferences = .default) {
        detached = preferences
    }

    // MARK: - Actions - Binding

    /// Binds the projection to the persistent store and, the first time a
    /// session has no record, imports the values the settings stored before
    /// the core owned them. Later launches find the record and import nothing.
    func bind(to browser: BrowserStore, legacy: LegacyAppPreferences) {
        detached = .default
        self.browser = browser
        guard browser.workspaceModel?.appPreferences == nil else { return }
        browser.sendAppPreferences(ImportAppPreferences(workspaceID: browser.family.workspaceID, legacy: legacy))
    }

    // MARK: - Actions - Translation

    /// Records a source language's choice through the core's alias rules. An
    /// unbound store has no core to apply them and keeps its rules.
    func setTranslationRule(sourceID: String, targetID: String, isEnabled: Bool) {
        send {
            SetTranslationRule(
                workspaceID: $0, sourceLanguage: sourceID, targetLanguage: targetID, isEnabled: isEnabled)
        }
    }

    /// Whether pages in `translation`'s source language translate into its
    /// target by themselves, as Always Translate turns on.
    func alwaysTranslates(_ translation: BrowserPageTranslation) -> Bool {
        automaticallyTranslates && preferences.translationRules.decision(for: translation.sourceID)?.target != nil
    }

    /// Turns Always Translate on or off for `translation`'s source language,
    /// which turns automatic translation on too.
    func setAlwaysTranslates(_ enabled: Bool, _ translation: BrowserPageTranslation) {
        setTranslationRule(sourceID: translation.sourceID, targetID: translation.targetID, isEnabled: enabled)
        if enabled { automaticallyTranslates = true }
    }

    // MARK: - Actions - Commands

    func send<Change: AppPreferenceIntent>(_ change: (UUID) -> Change) {
        guard let browser else { return }
        browser.sendAppPreferences(change(browser.family.workspaceID))
    }

    private func set(_ choice: AppPreferenceSwitch, to value: Bool, detached key: WritableKeyPath<AppPreferences, Bool>)
    {
        guard browser != nil else {
            detached[keyPath: key] = value
            return
        }
        send { SetAppPreferenceSwitch(workspaceID: $0, choice: choice, isOn: value) }
    }
}
