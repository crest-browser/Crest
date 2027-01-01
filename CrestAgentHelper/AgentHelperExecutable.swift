import Darwin
import Foundation
import Security

/// The helper at launch. Sparkle can move the running binary aside even
/// when the new app carries an identical copy.
struct AgentHelperExecutable {
    // MARK: - Types

    struct Session: Codable {
        let protocolVersion: String?
        let client: AgentClientInfo?
    }

    private struct FileIdentity: Equatable {
        let device: dev_t
        let inode: ino_t
    }

    // MARK: - Static Variables

    private static let sessionKey = "CREST_MCP_SESSION_V1"

    // MARK: - Variables

    private let path: String
    private let originalFile: FileIdentity
    private var rejectedFile: FileIdentity?
    private let requirement: SecRequirement

    private var replacementFile: FileIdentity? {
        var file = stat()
        guard stat(path, &file) == 0 else { return nil }
        let current = FileIdentity(device: file.st_dev, inode: file.st_ino)
        return current == originalFile ? nil : current
    }

    var updateMessage: String? {
        guard let replacementFile else { return nil }
        if replacementFile == rejectedFile { return AgentLinkRefusal.staleHelper.message }
        return "Crest was just updated. Try this tool again once the current calls finish."
    }

    // MARK: - Initializers

    init?() {
        var file = stat()
        var code: SecCode?
        var original: SecStaticCode?
        var requirement: SecRequirement?
        guard let path = Bundle.main.executableURL?.resolvingSymlinksInPath().path,
            stat(path, &file) == 0,
            SecCodeCopySelf([], &code) == errSecSuccess, let code,
            SecCodeCopyStaticCode(code, [], &original) == errSecSuccess, let original,
            SecCodeCopyDesignatedRequirement(original, [], &requirement) == errSecSuccess, let requirement
        else { return nil }
        self.path = path
        originalFile = FileIdentity(device: file.st_dev, inode: file.st_ino)
        self.requirement = requirement
    }

    // MARK: - Actions - Updates

    /// Keep the agent's pipes and process identity. Only the negotiated
    /// revision and client cross exec, never a tool request or its result.
    mutating func replaceIfUpdated(session: Session) {
        guard let replacementFile, replacementFile != rejectedFile else { return }
        // A successful exec never returns. Only try a failed update again
        // when another file appears at the installation path.
        defer { rejectedFile = replacementFile }
        var replacement: SecStaticCode?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &replacement) == errSecSuccess,
            let replacement, SecStaticCodeCheckValidity(replacement, [], requirement) == errSecSuccess,
            let data = try? JSONEncoder().encode(session),
            setenv(Self.sessionKey, data.base64EncodedString(), 1) == 0
        else { return }
        // This runs on a thread that holds signals back, and exec keeps that,
        // so the new helper would not stop when the agent asks it to.
        var none = sigset_t()
        var held = sigset_t()
        sigemptyset(&none)
        pthread_sigmask(SIG_SETMASK, &none, &held)
        execv(path, CommandLine.unsafeArgv)
        pthread_sigmask(SIG_SETMASK, &held, nil)
        unsetenv(Self.sessionKey)
    }

    static func takeSession() -> Session? {
        guard let value = getenv(sessionKey) else { return nil }
        defer { unsetenv(sessionKey) }
        guard let data = Data(base64Encoded: String(cString: value)) else { return nil }
        return try? JSONDecoder().decode(Session.self, from: data)
    }
}
