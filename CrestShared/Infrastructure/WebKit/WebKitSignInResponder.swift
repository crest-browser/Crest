import Foundation
import WebKit

/// A server's request for a user name and password during a WebKit load or
/// download. A challenge the core's rules prompt for goes to the core as a
/// question about `page`, which the page's Space's saved sign-in or the person
/// answers; one the rules leave to the system, cancel or step aside from never
/// reaches it.
@MainActor
struct WebKitSignInResponder: AuthenticationResponder {
    // MARK: - Variables

    let challenge: URLAuthenticationChallenge
    let page: WebKitEnginePage?

    /// The sign-in session of the page whose load was challenged, which
    /// forgets its attempt when the challenge is cancelled. A download has
    /// none.
    let session: BrowserHTTPAuthenticationSession?

    let completionHandler: @MainActor @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void

    // MARK: - Actions - Answering

    /// Answers the challenge the way the core's rules handle it. For a method
    /// only a credential the system holds answers, such as Negotiate, the
    /// rules first learn whether the system holds a Kerberos ticket.
    func answer() {
        let method = AuthenticationMethod(authenticationMethod: challenge.protectionSpace.authenticationMethod)
        guard method.usesSystemCredential else {
            BrowserAuthenticationChallenge(challenge).handling.respond(on: self)
            return
        }
        Task { @MainActor in
            let isHeld = await SystemKerberosCredential.isHeld()
            BrowserAuthenticationChallenge(challenge, hasSystemCredential: isHeld).handling.respond(on: self)
        }
    }

    func performDefaultHandling() {
        completionHandler(.performDefaultHandling, nil)
    }

    func cancelChallenge() {
        session?.authenticationFailed()
        completionHandler(.cancelAuthenticationChallenge, nil)
    }

    /// The system then raises the server's next scheme, such as NTLM after
    /// Negotiate, as a challenge of its own; with none, the load ends with the
    /// server's response.
    func tryNextScheme() {
        completionHandler(.rejectProtectionSpace, nil)
    }

    func promptForCredentials() {
        guard let page, let question = AuthenticationQuestion(challenge) else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        page.ask(question) { credential in
            guard let credential else {
                completionHandler(.cancelAuthenticationChallenge, nil)
                return
            }
            completionHandler(
                .useCredential,
                URLCredential(user: credential.username, password: credential.password, persistence: .none))
        }
    }
}
