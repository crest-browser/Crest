import Foundation

/// The sections of the Agents settings page.
///
/// Coding agents and scripts.
extension BrowserSettingsSection {
    static let agentAccess = BrowserSettingsSection(
        name: "agentAccess", title: "Agents",
        searchTerms:
            "allow agents to use Crest AI MCP model context protocol coding agents automation Claude Codex Cursor"
    )
    /// Shown while agents may use Crest.
    static let agentConnection = BrowserSettingsSection(
        name: "agentConnection", title: "Connect an Agent",
        searchTerms: "connect an agent command line terminal",
        isShown: { $0.agentPreferences.isOn })
    static let agentSpaces = BrowserSettingsSection(
        name: "agentSpaces", title: "Spaces",
        searchTerms: "agent Spaces allowed")
    static let agentScripts = BrowserSettingsSection(
        name: "agentScripts", title: "Scripts",
        searchTerms: "let agents run scripts in pages")
    /// Shown while an agent is connected.
    static let agentSessions = BrowserSettingsSection(
        name: "agentSessions", title: "Connected",
        searchTerms: "connected agents sessions activity stop all disconnect",
        isShown: { !$0.agentSessions.isEmpty })
    static let allowedAgents = BrowserSettingsSection(
        name: "allowedAgents", title: "Allowed agents",
        searchTerms: "allowed agents remove")
}
