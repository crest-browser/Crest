import SwiftUI

/// What decides whether a shell draws a section just now, beyond what the
/// core already decides for the pages it describes: Crest's state, how this
/// shell lays its pages out, and whether the Space whose page a result opens
/// is locked.
struct BrowserSettingsSearchContext {
    // MARK: - Variables

    let state: CoreState

    /// Whether this shell draws tab previews, which Appearance's preview
    /// sections set up.
    var drawsTabPreviews = true

    /// Which parts of the Autofill page this shell draws.
    var passwordLayout: BrowserPasswordSettingsLayout?

    /// Whether the Space whose page a result opens is locked, which hides
    /// every section of its page until it is unlocked.
    var isSpaceLocked = false

    // MARK: - Actions - Presence

    /// Whether the shell draws the section `target` opens at.
    @MainActor
    func shows(_ target: SettingsSearchTarget) -> Bool {
        (target.spaceTab == nil || !isSpaceLocked) && BrowserSettingsSectionPresence.shows(target.section, in: self)
    }
}
