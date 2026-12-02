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

    // MARK: - Mutators

    /// Keeps what Crest filled from `credential` too.
    mutating func keep(_ credential: BrowserCredential) {
        let login = Login(username: credential.descriptor.username, password: credential.password)
        if !logins.contains(login) { logins.append(login) }
    }
}
