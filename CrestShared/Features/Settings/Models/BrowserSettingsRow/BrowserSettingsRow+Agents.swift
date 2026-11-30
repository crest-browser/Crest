import Foundation

/// The rows of the Agents settings page that list themselves. Each Space,
/// connected agent and allowed agent is the person's own, so search finds
/// them by their section.
extension BrowserSettingsRow {
    // MARK: - Access

    static let allowAgents = BrowserSettingsRow(name: "allowAgents", title: "Allow agents to use Crest")
    static let agentsRunScripts = BrowserSettingsRow(name: "agentsRunScripts", title: "Let agents run scripts in pages")
    // MARK: - Connect an agent

    static let claudeCodeSetup = BrowserSettingsRow(name: "claudeCodeSetup", title: "Claude Code")
    static let codexSetup = BrowserSettingsRow(name: "codexSetup", title: "Codex")
    static let otherAgentsSetup = BrowserSettingsRow(name: "otherAgentsSetup", title: "Other agents")

    // MARK: - Connected

    static let stopAllAgents = BrowserSettingsRow(name: "stopAllAgents", title: "Stop All Agents")
}
