import SwiftUI

/// A section a shell draws only some of the time, on a page it draws itself
/// or by choice on a page the core describes, with the rule that says when.
/// The page draws the section by the same rule, so search lists it exactly
/// when the page shows it. Every other section the core lists is drawn
/// whenever its page is.
struct BrowserSettingsSectionPresence {
    // MARK: - Types

    typealias Rule = @MainActor (BrowserSettingsSearchContext) -> Bool

    // MARK: - Static Variables

    /// Agents' way to connect one, while agents may use Crest.
    static let agentConnection = Self(.agentConnection) { $0.state.agentPreferences.isOn }

    /// The agents connected now, while any is.
    static let agentSessions = Self(.agentSessions) { !$0.state.agentSessions.isEmpty }

    /// The saved passwords, where the Autofill page lists them rather than a
    /// sheet of their own.
    static let savedPasswords = Self(.savedPasswords) { $0.passwordLayout?.showsSavedPasswords ?? true }

    /// Which sidebar rows preview themselves, where the shell draws tab
    /// previews.
    static let hoverPreviews = Self(.hoverPreviews) { $0.drawsTabPreviews }

    /// Which sidebar rows preview themselves to a finger, where the shell
    /// draws tab previews.
    static let holdPreviews = Self(.holdPreviews) { $0.drawsTabPreviews }

    /// Where the windows show a page's address, which only a shell that
    /// lets the person place it draws.
    static let addressBar = Self(.addressBar) { _ in BrowserPlatformAddressBarSettingsSection.isDrawn }

    /// Appearance's preview of the window, which stands beside the page or
    /// in each group rather than as a section of its own.
    static let lookAndFeelPreview = Self(.lookAndFeelPreview) { _ in false }

    private static let all: [Self] = [
        agentConnection, agentSessions, savedPasswords, hoverPreviews, holdPreviews, addressBar, lookAndFeelPreview,
    ]

    // MARK: - Variables

    let section: SettingsSection
    private let rule: Rule

    // MARK: - Initializers

    private init(_ section: SettingsSection, rule: @escaping Rule) {
        self.section = section
        self.rule = rule
    }

    // MARK: - Actions - Presence

    /// Whether the shell draws the section in `context`.
    @MainActor
    func isShown(in context: BrowserSettingsSearchContext) -> Bool {
        rule(context)
    }

    /// Whether the shell draws `section` in `context`: by its rule where it
    /// has one, or whenever its page shows.
    @MainActor
    static func shows(_ section: SettingsSection, in context: BrowserSettingsSearchContext) -> Bool {
        all.first { $0.section == section }?.isShown(in: context) ?? true
    }
}
