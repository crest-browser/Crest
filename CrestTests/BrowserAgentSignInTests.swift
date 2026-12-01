import AppKit
import WebKit
import XCTest

@testable import Crest

/// An agent signs in with a login the person saved in Crest Passwords only
/// where they let it, in a tab it may use, and only once they agree; Crest
/// fills the form itself, and nothing the agent reads afterwards holds the
/// password, even once the page shows the field as text.
@MainActor
final class BrowserAgentSignInTests: XCTestCase {
    // MARK: - Static Variables

    private static let username = "person@example.com"
    private static let password = "saved-agent-secret"
    private static let address = "https://login.crest.test/sign-in"
    private static let signInDocument = """
        <!doctype html>
        <style>input { display: block; width: 220px; height: 32px; }</style>
        <h1>Sign in</h1>
        <form method="post">
          <input autocomplete="username">
          <input type="password" autocomplete="current-password">
          <button type="button">Sign In</button>
        </form>
        """
    private static let usernameStepDocument = """
        <!doctype html>
        <form method="post">
          <input autocomplete="username">
          <button type="button">Next</button>
        </form>
        """
    private static let passwordStepDocument = """
        <!doctype html>
        <form method="post">
          <input type="password" autocomplete="current-password">
          <button type="button">Sign In</button>
        </form>
        """
    /// A site's script that keeps a copy of what its password field holds.
    private static let passwordCopyScript = """
        <script>
          setInterval(() => {
            const field = document.querySelector("input[type=password]");
            if (field.value) window.copied = field.value;
          }, 10);
        </script>
        """

    // MARK: - Actions - Boundaries

    func testCrestFillsASavedLoginOnlyWhereThePersonLetsItAndAsksEachTime() async throws {
        let fixture = try BrowserAgentFixture()
        let browser = fixture.application.browser
        guard browser.credentialVault is InMemoryCredentialVault else {
            return XCTFail("The test must never reach the Keychain.")
        }
        let (tab, page, fields) = try await openSignInPage(fixture)
        let arguments: [String: AgentJSON] = ["tab": .string(tab.uuidString), "uid": .string(fields.password)]

        // Every refusal before the person is asked is the same answer, which
        // tells the agent nothing, such as whether a login is saved.
        // Off until the person turns it on for the tab's Space: turning it on
        // for another Space doesn't.
        await assertRefused(fixture, arguments, .signInUnavailable)
        try browser.addSpace()
        let other = try XCTUnwrap(browser.shownSpace)
        try fixture.core.send(AllowAgentSpace(spaceID: other.id, allowed: true))
        try fixture.core.send(SetAgentPasswordFill(spaceID: other.id, fillsPasswords: true))
        await assertRefused(fixture, arguments, .signInUnavailable)
        try fixture.core.send(SetAgentPasswordFill(spaceID: fixture.space.id, fillsPasswords: true))

        // A login another Space keeps is never offered.
        let url = try XCTUnwrap(URL(string: Self.address))
        try await browser.saveCredential(
            username: Self.username, password: Self.password, for: url, in: other.id)
        await assertRefused(fixture, arguments, .signInUnavailable)
        try await browser.saveCredential(
            username: Self.username, password: Self.password, for: url, in: fixture.space.id)

        // A button is no field of the form.
        await assertRefused(
            fixture, ["tab": .string(tab.uuidString), "uid": .string(fields.button)], .signInUnavailable)

        // Crest Passwords off for the Space.
        var preferences = fixture.space.settings.credentialPreferences
        preferences.isEnabled = false
        browser.updateCredentialPreferences(preferences, in: fixture.space.id)
        await assertRefused(fixture, arguments, .signInUnavailable)
        preferences.isEnabled = true
        browser.updateCredentialPreferences(preferences, in: fixture.space.id)

        // A locked Space and a private window are out of reach.
        browser.updateSpaceAccessPolicy(.deviceOwnerAuthentication, in: fixture.space.id)
        await assertRefused(fixture, arguments, .rejected(.agentTabUnavailable(AgentTabUnavailable(tabID: tab))))
        browser.unlockForTesting(fixture.space.value.seed)
        browser.updateSpaceAccessPolicy(.open, in: fixture.space.id)
        fixture.windows.openPrivateWindow()
        defer { fixture.application.closePrivateBrowsingWindow() }
        let privateTab = try XCTUnwrap(fixture.application.privateBrowser.shownTab)
        await assertRefused(
            fixture, ["tab": .string(privateTab.id.uuidString), "uid": .string(fields.password)],
            .rejected(.agentTabUnavailable(AgentTabUnavailable(tabID: privateTab.id))))
        XCTAssertTrue(fixture.answers.signIns.isEmpty, "Nothing out of bounds asks the person.")

        // A form that would send the password to another site or put it in
        // an address is never filled or asked about: one without a method,
        // one that posts elsewhere, or one whose button does either.
        let form = #"<form method="post">"#
        let button = #"<button type="button">"#
        let elsewhere = "https://elsewhere.crest.test/sign-in"
        for document in [
            Self.signInDocument.replacingOccurrences(of: form, with: "<form>"),
            Self.signInDocument.replacingOccurrences(of: form, with: #"<form method="post" action="\#(elsewhere)">"#),
            Self.signInDocument.replacingOccurrences(of: button, with: #"<button formaction="\#(elsewhere)">"#),
            Self.signInDocument.replacingOccurrences(of: button, with: #"<button formmethod="get">"#),
            Self.signInDocument.replacingOccurrences(
                of: "</form>", with: #"<input type="image" alt="Go" formaction="\#(elsewhere)"></form>"#),
        ] {
            let field = try await show(document, in: page, tab: tab, fixture)
            await assertRefused(
                fixture, ["tab": .string(tab.uuidString), "uid": .string(field)], .signInUnavailable)
        }
        XCTAssertTrue(fixture.answers.signIns.isEmpty, "No form that sends the password elsewhere asks the person.")

        // The person is asked, naming the agent, the site, the Space and the
        // login, and may decline; the agent isn't asked about again on that
        // site in that Space until it disconnects.
        let password = try await show(Self.signInDocument, in: page, tab: tab, fixture)
        let signIn: [String: AgentJSON] = ["tab": .string(tab.uuidString), "uid": .string(password)]
        fixture.answers.signsIn = false
        await assertRefused(fixture, signIn, .signInDeclined)
        let asked = try XCTUnwrap(fixture.answers.signIns.last)
        XCTAssertEqual(asked.agentName, "Test")
        XCTAssertEqual(asked.site, "login.crest.test")
        XCTAssertEqual(asked.spaceName, fixture.space.value.settings.name)
        XCTAssertEqual(asked.logins.map(\.username), [Self.username])
        XCTAssertNil(page.credentialFillRequest, "A declined fill leaves no popup behind.")
        try await assertFields(of: page, hold: ["", ""])
        fixture.answers.signsIn = true
        await assertRefused(fixture, signIn, .signInDeclined)
        XCTAssertEqual(fixture.answers.signIns.count, 1)
    }

    // MARK: - Actions - Filling

    func testAFilledPasswordNeverReachesWhatTheAgentReads() async throws {
        let fixture = try BrowserAgentFixture()
        let browser = fixture.application.browser
        guard browser.credentialVault is InMemoryCredentialVault else {
            return XCTFail("The test must never reach the Keychain.")
        }
        let url = try XCTUnwrap(URL(string: Self.address))
        try await browser.saveCredential(
            username: Self.username, password: Self.password, for: url, in: fixture.space.id)
        try fixture.core.send(SetAgentPasswordFill(spaceID: fixture.space.id, fillsPasswords: true))
        let (tab, page, fields) = try await openSignInPage(fixture)
        let reference: [String: AgentJSON] = ["tab": .string(tab.uuidString)]

        let filled = try await fixture.message(
            "fill_credential", ["tab": .string(tab.uuidString), "uid": .string(fields.username)])
        try await assertFields(of: page, hold: [Self.username, Self.password])
        XCTAssertEqual(fixture.answers.signIns.count, 1)
        XCTAssertNil(page.credentialFillRequest, "The fill leaves no popup behind.")
        let activity = try XCTUnwrap(
            fixture.core.state.agentSessions.first { $0.sessionID == fixture.sessionID }?.activity.last)
        XCTAssertEqual(activity.kind, .filledPassword)
        XCTAssertEqual(activity.subject, "login.crest.test")

        var read = [filled]
        read.append(try await fixture.message("take_snapshot", reference))
        // A "Show password" button turns the field into a text field.
        _ = try await page.webView.evaluateJavaScript("document.querySelector('input[type=password]').type = 'text'")
        read.append(try await fixture.message("take_snapshot", reference))
        read.append(try await fixture.message("read_page_text", reference))
        for text in read { XCTAssertFalse(text.contains(Self.password), text) }
        XCTAssertFalse(filled.contains(Self.username))
        // The field reads as a password before and after it shows as text.
        XCTAssertTrue(read[1].contains("[password]"), read[1])
        XCTAssertTrue(read[2].contains("[password]"), read[2])

        // A login filled on a username step fills no password step after it
        // by itself: the person is asked again.
        let loaded = page.completedNavigationCount
        page.webView.loadSimulatedRequest(URLRequest(url: url), responseHTML: Self.usernameStepDocument)
        try await waitUntil { page.completedNavigationCount > loaded }
        let step = try await fixture.message("take_snapshot", reference)
        let username = try Self.uid(in: step) { $0.contains("- textbox") }
        _ = try await fixture.message("fill_credential", reference.merging(["uid": .string(username)]) { $1 })
        try await assertFields(of: page, hold: [Self.username])
        XCTAssertEqual(fixture.answers.signIns.count, 2)
        let origin = try XCTUnwrap(CredentialOrigin(url: url))
        XCTAssertFalse(page.credentialState.awaitsPasswordStep(at: origin, now: .now))
    }

    /// A login the person chose on a username step fills nothing for an
    /// agent's sign-in on the password step: while the person is asked,
    /// Crest shows no popup there and has no login of theirs to fill by
    /// itself.
    func testALoginThePersonChoseFillsNothingForAnAgentBeforeTheyAnswer() async throws {
        let fixture = try BrowserAgentFixture()
        let browser = fixture.application.browser
        guard browser.credentialVault is InMemoryCredentialVault else {
            return XCTFail("The test must never reach the Keychain.")
        }
        let url = try XCTUnwrap(URL(string: Self.address))
        let origin = try XCTUnwrap(CredentialOrigin(url: url))
        try await browser.saveCredential(
            username: Self.username, password: Self.password, for: url, in: fixture.space.id)
        try fixture.core.send(SetAgentPasswordFill(spaceID: fixture.space.id, fillsPasswords: true))
        let (tab, page) = try await openPage(fixture, showing: Self.usernameStepDocument)

        // The person focuses the username field and chooses the saved login.
        _ = try await page.webView.callAsyncJavaScript(
            "const input = document.querySelector('input'); input.blur(); input.focus();", arguments: [:], in: nil,
            contentWorld: .page)
        try await waitUntil("the person's suggestions") { page.credentialFillRequest != nil }
        let offered = try XCTUnwrap(page.credentialFillRequest)
        let logins = try await browser.credentialSuggestions(for: origin, in: fixture.space.id)
        let saved = try await browser.credential(id: try XCTUnwrap(logins.first).id, in: fixture.space.id)
        let credential = try XCTUnwrap(saved)
        try await page.fillCredential(credential, for: offered.id)
        XCTAssertTrue(page.credentialState.awaitsPasswordStep(at: origin, now: .now))

        // The agent signs in on the password step, and the person declines.
        let loaded = page.completedNavigationCount
        page.webView.loadSimulatedRequest(URLRequest(url: url), responseHTML: Self.passwordStepDocument)
        try await waitUntil { page.completedNavigationCount > loaded }
        let reference: [String: AgentJSON] = ["tab": .string(tab.uuidString)]
        let step = try await fixture.message("take_snapshot", reference)
        let password = try Self.uid(in: step) { $0.contains("[password]") }
        fixture.answers.whileAskedToSignIn = {
            let shown = BrowserCredentialChromePresentation.resolve(
                saveCandidate: nil, fillRequest: page.credentialFillRequest)
            XCTAssertEqual(shown, .none, "Nothing fills the password step before the person answers.")
        }
        fixture.answers.signsIn = false
        await assertRefused(fixture, reference.merging(["uid": .string(password)]) { $1 }, .signInDeclined)
        XCTAssertEqual(fixture.answers.signIns.count, 1)
        try await assertFields(of: page, hold: [""])
        XCTAssertFalse(page.credentialState.awaitsPasswordStep(at: origin, now: .now))
    }

    /// Turning scripts on, once sign-in is off, lets go of every page Crest
    /// filled a password into for an agent, so no script reads the password:
    /// not in the page, where its site keeps a copy, nor in a page the agent
    /// left, which Back would restore from the back-forward cache.
    func testNoScriptReadsAPasswordCrestFilledForAnAgent() async throws {
        let fixture = try BrowserAgentFixture()
        let browser = fixture.application.browser
        guard browser.credentialVault is InMemoryCredentialVault else {
            return XCTFail("The test must never reach the Keychain.")
        }
        let url = try XCTUnwrap(URL(string: Self.address))
        try await browser.saveCredential(
            username: Self.username, password: Self.password, for: url, in: fixture.space.id)
        try fixture.core.send(SetAgentPasswordFill(spaceID: fixture.space.id, fillsPasswords: true))
        let keepsCopy = Self.signInDocument + Self.passwordCopyScript
        let (tab, page) = try await openPage(fixture, showing: keepsCopy)
        let reference: [String: AgentJSON] = ["tab": .string(tab.uuidString)]

        // The agent signs in, then again on the site's next page, so the
        // first filled page waits for Back.
        for address in [Self.address, Self.address + "/again"] {
            let loaded = page.completedNavigationCount
            page.webView.loadSimulatedRequest(
                URLRequest(url: try XCTUnwrap(URL(string: address))), responseHTML: keepsCopy)
            try await waitUntil { page.completedNavigationCount > loaded }
            let outline = try await fixture.message("take_snapshot", reference)
            let field = try Self.uid(in: outline) { $0.contains("[password]") }
            _ = try await fixture.message("fill_credential", reference.merging(["uid": .string(field)]) { $1 })
            try await waitUntil("the site's copy") {
                try await page.webView.callAsyncJavaScript(
                    "return window.copied", arguments: [:], in: nil, contentWorld: .page) as? String == Self.password
            }
        }

        try fixture.core.send(SetAgentPasswordFill(spaceID: fixture.space.id, fillsPasswords: false))
        try fixture.core.send(SetAgentScripts(spaceID: fixture.space.id, runsScripts: true))
        let readsEverything = reference.merging([
            "function": .string(
                "return [String(window.copied), ...[...document.querySelectorAll('input')].map((input) => input.value)];"
            )
        ]) { $1 }
        let read = try await fixture.message("evaluate_script", readsEverything)
        XCTAssertFalse(read.contains(Self.password), read)
        let reopened = try fixture.page(for: tab)
        XCTAssertFalse(reopened === page, "The filled page went, with what its back-forward cache kept.")
        // Back restores a page from that cache with its scripts' state, which
        // still holds the site's copy.
        let committed = reopened.committedNavigationCount
        _ = try? await fixture.message("navigate", reference.merging(["action": .string("back")]) { $1 })
        try await waitUntil("Back") {
            !reopened.live.isLoading && reopened.live.pendingURL == nil
                && (reopened.committedNavigationCount > committed || reopened.live.failure != nil)
        }
        let back = try await fixture.message("evaluate_script", readsEverything)
        XCTAssertFalse(back.contains(Self.password), back)
    }

    // MARK: - Actions - Helpers

    /// A tab of the fixture's Space showing `document` at the sign-in
    /// address, and its page.
    private func openPage(_ fixture: BrowserAgentFixture, showing document: String) async throws
        -> (UUID, BrowserPage)
    {
        let opening = try await fixture.invoke(
            "open_tab", ["space": .string(fixture.space.id.uuidString), "url": .string(Self.address)])
        let tab = try XCTUnwrap(opening["tab"]?["id"]?.string.flatMap(UUID.init(uuidString:)))
        let page = try fixture.page(for: tab)
        let loaded = page.completedNavigationCount
        page.webView.loadSimulatedRequest(
            URLRequest(url: try XCTUnwrap(URL(string: Self.address))), responseHTML: document)
        try await waitUntil { page.completedNavigationCount > loaded && page.live.url == Self.address }
        return (tab, page)
    }

    /// Shows `document` at the sign-in address in `page` of tab `tab`, and
    /// answers the uid of its password field.
    private func show(_ document: String, in page: BrowserPage, tab: UUID, _ fixture: BrowserAgentFixture)
        async throws -> String
    {
        let loaded = page.completedNavigationCount
        page.webView.loadSimulatedRequest(
            URLRequest(url: try XCTUnwrap(URL(string: Self.address))), responseHTML: document)
        try await waitUntil { page.completedNavigationCount > loaded }
        let outline = try await fixture.message("take_snapshot", ["tab": .string(tab.uuidString)])
        return try Self.uid(in: outline) { $0.contains("[password]") }
    }

    /// A tab of the fixture's Space showing a sign-in form, its page, and the
    /// uids of the form's username field, password field and button.
    private func openSignInPage(_ fixture: BrowserAgentFixture) async throws
        -> (UUID, BrowserPage, (username: String, password: String, button: String))
    {
        let (tab, page) = try await openPage(fixture, showing: Self.signInDocument)
        let outline = try await fixture.message("take_snapshot", ["tab": .string(tab.uuidString)])
        let username = try Self.uid(in: outline) { $0.contains("- textbox") && !$0.contains("[password]") }
        let password = try Self.uid(in: outline) { $0.contains("- textbox") && $0.contains("[password]") }
        let button = try Self.uid(in: outline) { $0.contains("- button") }
        return (tab, page, (username, password, button))
    }

    /// The uid of the first element of `outline` whose line `matching` picks.
    private static func uid(in outline: String, _ matching: (String) -> Bool) throws -> String {
        let line = try XCTUnwrap(outline.split(separator: "\n").map(String.init).first(where: matching), outline)
        return String(try XCTUnwrap(line.firstMatch(of: /\[uid=(e\d+)\]/), line).1)
    }

    /// Fails the test unless `fill_credential` refuses `arguments` with
    /// `expected`.
    private func assertRefused(
        _ fixture: BrowserAgentFixture, _ arguments: [String: AgentJSON], _ expected: BrowserAgentFailure,
        file: StaticString = #filePath, line: UInt = #line
    ) async {
        do {
            let answer = try await fixture.message("fill_credential", arguments)
            XCTFail("fill_credential should refuse, but answered: \(answer)", file: file, line: line)
        } catch let failure as BrowserAgentFailure {
            XCTAssertEqual(failure.message, expected.message, file: file, line: line)
        } catch {
            XCTFail("fill_credential failed unexpectedly: \(error)", file: file, line: line)
        }
    }

    /// Fails the test unless the form's username and password fields hold
    /// `values`, as the page reads them.
    private func assertFields(of page: BrowserPage, hold values: [String], line: UInt = #line) async throws {
        let held =
            try await page.webView.evaluateJavaScript(
                "[...document.querySelectorAll('form input')].map((input) => input.value)") as? [String]
        XCTAssertEqual(held, values, line: line)
    }
}
