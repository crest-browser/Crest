import Foundation

/// What Crest filled into a page for agents: the username and password of
/// each saved login it filled there. A page keeps it with its mark of having
/// been filled for an agent, and both go with the page. It never describes
/// the values, so a log, a debugger or a crash report shows neither.
struct BrowserAgentFill: Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    // MARK: - Types

    /// One saved login Crest filled.
    private struct Login: Hashable, Sendable {
        let username: String
        let password: String
    }

    // MARK: - Variables

    /// Each login Crest filled, once, in the order it filled them.
    private var logins: [Login] = []

    var description: String { "BrowserAgentFill(logins: \(logins.count), values: <redacted>)" }
    var debugDescription: String { description }
    var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }

    // MARK: - Initializers

    /// What Crest filled from `credential`.
    init(_ credential: BrowserCredential) {
        keep(credential)
    }

    /// What Crest filled into any of `pages`, or nil when it filled none of
    /// them for an agent.
    @MainActor init?(filling pages: some Sequence<BrowserPage>) {
        let logins = pages.compactMap(\.agentFill).flatMap(\.logins)
        guard !logins.isEmpty else { return nil }
        for login in logins where !self.logins.contains(login) { self.logins.append(login) }
    }

    // MARK: - Actions - Input

    /// Whether an agent's input to `page` now would change what Crest
    /// filled: a field Crest filled for an agent's sign-in that the person
    /// hasn't edited since, or a field that holds one of these passwords.
    @MainActor func isReached(byInputTo page: BrowserPage) async -> Bool {
        await page.agentInputReachesFill(passwords: logins.map(\.password))
    }

    // MARK: - Mutators

    /// Keeps what Crest filled from `credential` too.
    mutating func keep(_ credential: BrowserCredential) {
        let login = Login(username: credential.descriptor.username, password: credential.password)
        if !logins.contains(login) { logins.append(login) }
    }
}
