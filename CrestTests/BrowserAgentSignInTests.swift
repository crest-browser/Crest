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
        // one that posts elsewhere, or one whose button does either. Fields
        // outside a form, which only the page's script could send, aren't
        // either.
        let form = #"<form method="post">"#
        let button = #"<button type="button">"#
        let elsewhere = "https://elsewhere.crest.test/sign-in"
        for document in [
            Self.signInDocument.replacingOccurrences(of: form, with: "<form>"),
            Self.signInDocument.replacingOccurrences(of: form, with: "<div>")
                .replacingOccurrences(of: "</form>", with: "</div>"),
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

        // The agent can't change a field Crest filled, which would leave a
        // near copy of the password no comparison finds once the page shows
        // it as text. After the fill, the password field has the focus.
        let edits: [(String, [String: AgentJSON])] = [
            ("type_text", ["text": .string("x")]), ("press_key", ["key": .string("Backspace")]),
            ("press_key", ["key": .string("v"), "modifiers": .array([.string("Command")])]),
            ("fill", ["uid": .string(fields.password), "value": .string("x")]),
            ("fill", ["uid": .string(fields.password), "value": .string("")]),
            ("fill", ["uid": .string(fields.username), "value": .string("x")]),
        ]
        for (tool, arguments) in edits {
            await assertRefused(fixture, tool: tool, reference.merging(arguments) { $1 }, .filledField)
        }
        // A filled field the page disabled takes no focus, and stays as it is.
        _ = try await page.webView.evaluateJavaScript(
            "document.activeElement.blur(); document.querySelector('input[type=password]').disabled = true")
        await assertRefused(
            fixture, tool: "fill", reference.merging(["uid": .string(fields.password), "value": .string("")]) { $1 },
            BrowserAgentFillRefusal.notFocused.failure(uid: fields.password, value: ""))
        _ = try await page.webView.evaluateJavaScript(
            "document.querySelector('input[type=password]').disabled = false")
        _ = try await page.webView.evaluateJavaScript("document.querySelector('input[type=password]').focus()")
        // Moving in the field changes nothing, and the agent may send the form.
        _ = try await fixture.message("press_key", reference.merging(["key": .string("ArrowLeft")]) { $1 })
        try await assertFields(of: page, hold: [Self.username, Self.password])
        _ = try await page.webView.evaluateJavaScript(
            """
            document.querySelector('form').addEventListener(
              'submit', (event) => { event.preventDefault(); window.sent = true; });
            """)
        _ = try await fixture.message("press_key", reference.merging(["key": .string("Enter")]) { $1 })
        let sent = try await page.webView.evaluateJavaScript("window.sent === true") as? Bool
        XCTAssertEqual(sent, true)
        try await assertFields(of: page, hold: [Self.username, Self.password])

        // No capture shows the password, not even as dots, which tell its
        // length.
        await assertRefused(fixture, tool: "screenshot", reference, .filledPasswordShown)
        var read = [filled]
        read.append(try await fixture.message("take_snapshot", reference))
        // A "Show password" button turns the field into a text field.
        _ = try await page.webView.evaluateJavaScript("document.querySelector('input[type=password]').type = 'text'")
        read.append(try await fixture.message("take_snapshot", reference))
        read.append(try await fixture.message("read_page_text", reference))
        await assertRefused(fixture, tool: "screenshot", reference, .filledPasswordShown)
        // The field reads as a password before and after it shows as text.
        XCTAssertTrue(read[1].contains("[password]"), read[1])
        XCTAssertTrue(read[2].contains("[password]"), read[2])

        // Another "Show password" button swaps in a new text field holding a
        // copy, which no agent's input may change either.
        _ = try await page.webView.evaluateJavaScript(
            """
            const field = document.querySelector('input[autocomplete=current-password]');
            const copy = document.createElement('input');
            copy.value = field.value;
            field.replaceWith(copy);
            """)
        let swapped = try await fixture.message("take_snapshot", reference)
        read.append(swapped)
        read.append(try await fixture.message("read_page_text", reference))
        let copy = try Self.uid(in: swapped) { $0.contains("[value=\"\(BrowserAgentFill.hiddenText)\"]") }
        await assertRefused(
            fixture, tool: "fill", reference.merging(["uid": .string(copy), "value": .string("x")]) { $1 },
            .filledField)
        await assertRefused(fixture, tool: "type_text", reference.merging(["text": .string("x")]) { $1 }, .filledField)
        // Where Enter is a new line, which would split the copy into parts
        // no answer hides, it is refused too.
        let multiline = [
            "document.createElement('textarea')",
            "Object.assign(document.createElement('div'), { contentEditable: 'true' })",
        ]
        for made in multiline {
            _ = try await page.webView.callAsyncJavaScript(
                """
                const lines = \(made);
                document.body.append(lines);
                lines[lines.isContentEditable ? 'textContent' : 'value'] = password;
                lines.focus();
                """, arguments: ["password": Self.password], in: nil, contentWorld: .page)
            await assertRefused(
                fixture, tool: "press_key", reference.merging(["key": .string("Enter")]) { $1 }, .filledField)
            _ = try await page.webView.evaluateJavaScript("document.activeElement.remove()")
        }
        await assertRefused(fixture, tool: "screenshot", reference, .filledPasswordShown)
        for text in read { XCTAssertFalse(text.contains(Self.password), text) }
        XCTAssertFalse(filled.contains(Self.username))

        // A login filled on a username step fills no password step after it
        // by itself: the person is asked again.
        let loaded = page.completedNavigationCount
        page.webView.loadSimulatedRequest(URLRequest(url: url), responseHTML: Self.usernameStepDocument)
        try await waitUntil { page.completedNavigationCount > loaded }
        // A frame of the page's own site that shows the password keeps the
        // page from being captured too; once it goes, the page may be
        // captured again.
        // The frame may show it as text or in a field of its own.
        for shown in ["'<p>' + password + '</p>'", #"'<input value="' + password + '">'"#] {
            _ = try await page.webView.callAsyncJavaScript(
                """
                const frame = document.createElement('iframe');
                frame.srcdoc = \(shown);
                await new Promise((loaded) => { frame.onload = loaded; document.body.append(frame); });
                """, arguments: ["password": Self.password], in: nil, contentWorld: .page)
            await assertRefused(fixture, tool: "screenshot", reference, .filledPasswordShown)
            _ = try await page.webView.evaluateJavaScript("document.querySelector('iframe').remove()")
        }
        let screenshot = try XCTUnwrap(BrowserAgentTool.named("screenshot"))
        let shot = try await screenshot.perform(
            BrowserAgentCall(
                agents: fixture.agents, link: fixture.link, sessionID: fixture.sessionID,
                arguments: .object(reference)))
        XCTAssertEqual(shot.content.first?.type, .image)
        let step = try await fixture.message("take_snapshot", reference)
        let username = try Self.uid(in: step) { $0.contains("- textbox") }
        _ = try await fixture.message("fill_credential", reference.merging(["uid": .string(username)]) { $1 })
        try await assertFields(of: page, hold: [Self.username])
        XCTAssertEqual(fixture.answers.signIns.count, 2)
        let origin = try XCTUnwrap(CredentialOrigin(url: url))
        XCTAssertFalse(page.credentialState.awaitsPasswordStep(at: origin, now: .now))
    }

    /// What a page does with a password Crest filled for an agent stays out
    /// of every answer about it while the page is open: the page logs its
    /// form, sends it by GET, which puts the login in its address and in its
    /// request, and shows the password as text; and waiting for text or an
    /// address never matches inside it.
    func testWhatAPageDoesWithAFilledPasswordStaysOutOfEveryAnswer() async throws {
        let fixture = try BrowserAgentFixture()
        let browser = fixture.application.browser
        guard browser.credentialVault is InMemoryCredentialVault else {
            return XCTFail("The test must never reach the Keychain.")
        }
        let password = #"saved agent/"secret"+&é"#
        let url = try XCTUnwrap(URL(string: Self.address))
        try await browser.saveCredential(username: Self.username, password: password, for: url, in: fixture.space.id)
        try fixture.core.send(SetAgentPasswordFill(spaceID: fixture.space.id, fillsPasswords: true))
        let (tab, page, fields) = try await openSignInPage(fixture)
        let reference: [String: AgentJSON] = ["tab": .string(tab.uuidString)]
        _ = try await fixture.message("fill_credential", reference.merging(["uid": .string(fields.password)]) { $1 })

        // The form goes by GET, form-encoded, to a page that logs what its
        // address holds, as JSON too, and shows the password.
        let next = try XCTUnwrap(
            URL(string: "https://login.crest.test/next?" + Self.formEncoded(["user": Self.username, "p": password])))
        let loaded = page.completedNavigationCount
        page.webView.loadSimulatedRequest(
            URLRequest(url: next),
            responseHTML: """
                <!doctype html>
                <title>Welcome</title>
                <p>Signed in.</p>
                <p id="shown"></p>
                <script>
                  const sent = new URLSearchParams(location.search);
                  console.log("form", JSON.stringify({ user: sent.get("user"), password: sent.get("p") }));
                  console.log(sent.get("p"));
                  document.getElementById("shown").textContent = "Your password is " + sent.get("p");
                  // A request carrying the same address, as WebKit's observer
                  // reports the page's requests to Crest.
                  webkit.messageHandlers.crestAgentActivity.postMessage({ kind: "network",
                    url: location.origin + "/collect?" + location.search.slice(1), type: "fetch", status: 200,
                    duration: 1, bytes: 0, start: Date.now() });
                </script>
                """)
        try await waitUntil { page.completedNavigationCount > loaded }

        var answers: [String] = []
        for (tool, arguments) in [
            ("list_console_messages", reference), ("list_network_requests", reference), ("list_tabs", [:]),
            ("take_snapshot", reference), ("read_page_text", reference),
            ("wait_for", reference.merging(["url": .string("/next?")]) { $1 }),
            ("wait_for", reference.merging(["text": .string("Your password is")]) { $1 }),
            ("search_history", [:]),
            // A tab passed to a tool that takes none leaves its answer as it
            // was, about every tab.
            ("list_tabs", ["tab": .string(UUID().uuidString)]),
            ("search_history", ["tab": .string(UUID().uuidString)]),
        ] as [(String, [String: AgentJSON])] {
            answers.append(try await fixture.message(tool, arguments))
        }
        let requests = try await fixture.invoke("list_network_requests", reference)
        guard case .array(let listed) = requests["requests"] else { return XCTFail("\(requests)") }
        for request in listed {
            if let id = request["id"] {
                answers.append(try await fixture.message("get_network_request", reference.merging(["id": id]) { $1 }))
            }
        }
        // The console, the request and the tab's address show where the
        // login was, not what it is.
        XCTAssertTrue(answers[0].contains(BrowserAgentFill.hiddenText), answers[0])
        XCTAssertTrue(answers[1].contains("/collect?user=\(BrowserAgentFill.hiddenText)&p="), answers[1])
        XCTAssertTrue(answers[2].contains("/next?user=\(BrowserAgentFill.hiddenText)&p="), answers[2])
        for answer in answers {
            for spelling in Self.spellings(of: password) + Self.spellings(of: "agent/") {
                XCTAssertFalse(answer.contains(spelling), "\(spelling) in \(answer)")
            }
            for spelling in Self.spellings(of: Self.username) {
                XCTAssertFalse(answer.contains("user=" + spelling), "\(spelling) in \(answer)")
            }
        }

        // A second login whose password holds the first's is hidden whole,
        // not only the part the two share.
        let longer = password + "-longer"
        try await browser.saveCredential(username: "other", password: longer, for: url, in: fixture.space.id)
        let saved = try await browser.credentialSuggestions(for: url, in: fixture.space.id)
        let other = try XCTUnwrap(saved.first { $0.username == "other" })
        let second = try await browser.credential(id: other.id, in: fixture.space.id)
        page.keepAgentFill(try XCTUnwrap(second))
        _ = try await page.webView.callAsyncJavaScript(
            "document.getElementById('shown').textContent = 'Now it is ' + longer;", arguments: ["longer": longer],
            in: nil, contentWorld: .page)
        let both = try await fixture.message("read_page_text", reference)
        XCTAssertTrue(both.contains("Now it is \(BrowserAgentFill.hiddenText)"), both)
        XCTAssertFalse(both.contains("-longer"), both)

        // Neither a wait nor a search of history matches inside the
        // password, so no run of them can spell it out.
        let searched = try await fixture.message("search_history", ["query": .string("secret")])
        XCTAssertFalse(searched.contains("/next"), searched)
        for arguments in [
            ["url": AgentJSON.string("p=saved")], ["text": .string("Your password is saved")],
            ["text": .string("agent/")],
        ] {
            await assertRefused(
                fixture, tool: "wait_for",
                reference.merging(arguments) { $1 }.merging(["timeout_ms": .number(300)]) { $1 },
                arguments["url"] == nil
                    ? .timedOut : .refused("The tab's address didn't come to contain p=saved in time."))
        }

        // A limit that falls inside the password leaves none of it: the
        // text is hidden first and cut after.
        let padding = String(repeating: "x", count: 996)
        _ = try await page.webView.callAsyncJavaScript(
            "document.body.textContent = padding + password;", arguments: ["padding": padding, "password": password],
            in: nil, contentWorld: .page)
        let cut = try await fixture.message("read_page_text", reference.merging(["max_chars": .number(1000)]) { $1 })
        XCTAssertTrue(cut.contains(padding + BrowserAgentFill.hiddenText.prefix(4) + "\n"), cut)

        // Characters of several UTF-16 units don't let the page's own cut,
        // further on, leave the start of the password inside the limit:
        // here that cut falls eight units into the password.
        let flag = "\u{1F1F0}\u{1F1F7}"
        let flags = String(repeating: flag, count: (1000 + 36 * longer.utf16.count - 8) / 4)
        _ = try await page.webView.callAsyncJavaScript(
            "document.body.textContent = flags + password;", arguments: ["flags": flags, "password": password],
            in: nil, contentWorld: .page)
        let wide = try await fixture.message("read_page_text", reference.merging(["max_chars": .number(1000)]) { $1 })
        XCTAssertFalse(wide.contains(flag + password.prefix(1)), wide)

        // Passwords hidden past the limit take nothing from the text
        // before it.
        let head = String(repeating: "x", count: 997) + "END"
        let after = String(repeating: password + " ", count: 20) + String(repeating: "y", count: 2000)
        _ = try await page.webView.callAsyncJavaScript(
            "document.body.textContent = head + after;", arguments: ["head": head, "after": after],
            in: nil, contentWorld: .page)
        let whole = try await fixture.message("read_page_text", reference.merging(["max_chars": .number(1000)]) { $1 })
        XCTAssertTrue(whole.contains(head + "\n"), whole)
    }

    /// The username Crest filled for an agent stays out of the outline, as a
    /// password does, until the person edits its field: an edit the page's
    /// own script makes doesn't count, and neither can an agent's.
    func testTheUsernameCrestFilledStaysOutOfTheOutlineUntilThePersonEditsIt() async throws {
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
        _ = try await fixture.message("fill_credential", reference.merging(["uid": .string(fields.username)]) { $1 })
        try await assertFields(of: page, hold: [Self.username, Self.password])
        let usernameLine = { (outline: String) in
            try XCTUnwrap(
                outline.split(separator: "\n").first { $0.contains("[uid=\(fields.username)]") }.map(String.init))
        }

        var line = try usernameLine(try await fixture.message("take_snapshot", reference))
        XCTAssertTrue(line.contains("[filled by Crest]"), line)
        XCTAssertFalse(line.contains(Self.username), line)
        // The page's own script edits the field.
        _ = try await page.webView.evaluateJavaScript(
            """
            const field = document.querySelector('input[autocomplete=username]');
            field.value = field.value;
            field.dispatchEvent(new InputEvent('input', { bubbles: true }));
            """)
        line = try usernameLine(try await fixture.message("take_snapshot", reference))
        XCTAssertFalse(line.contains(Self.username), line)
        await assertRefused(
            fixture, tool: "fill", reference.merging(["uid": .string(fields.username), "value": .string("x")]) { $1 },
            .filledField)

        // The person edits it, as the credential bridge hears a trusted edit
        // once no agent's input is on its way.
        try await waitUntil("the person's edit") {
            try await page.webView.callAsyncJavaScript(
                "return globalThis.__crestCredentialBridge?.editForTesting(selector) === true;",
                arguments: ["selector": "input[autocomplete=username]"], in: nil,
                contentWorld: BrowserCredentialContentBridge.contentWorld) as? Bool == true
        }
        line = try usernameLine(try await fixture.message("take_snapshot", reference))
        XCTAssertTrue(line.contains(Self.username), line)
        XCTAssertFalse(line.contains("[filled by Crest]"), line)
        _ = try await fixture.message(
            "fill", reference.merging(["uid": .string(fields.username), "value": .string("other@example.com")]) { $1 })
        try await assertFields(of: page, hold: ["other@example.com", Self.password])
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

        // The other way round, a page an agent ran a script in goes once
        // agents may sign in there, with whatever the script left running.
        let scripted = try fixture.page(for: tab)
        try fixture.core.send(SetAgentScripts(spaceID: fixture.space.id, runsScripts: false))
        try fixture.core.send(SetAgentPasswordFill(spaceID: fixture.space.id, fillsPasswords: true))
        _ = try? await fixture.message("fill_credential", reference.merging(["uid": .string("e1")]) { $1 })
        XCTAssertFalse(try fixture.page(for: tab) === scripted, "The scripted page went before any login filled.")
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

    /// `fields` as a form sends them by GET: each name and value
    /// percent-encoded, with a space as +.
    private static func formEncoded(_ fields: KeyValuePairs<String, String>) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "*-._ ")
        return fields.map { name, value in
            [name, value].map {
                ($0.addingPercentEncoding(withAllowedCharacters: allowed) ?? $0).replacingOccurrences(
                    of: " ", with: "+")
            }.joined(separator: "=")
        }.joined(separator: "&")
    }

    /// How an answer could spell `value`: as it is, percent-encoded,
    /// form-encoded, and escaped for JSON once and twice.
    private static func spellings(of value: String) -> [String] {
        let json = { (text: String) in
            String(decoding: (try? JSONEncoder().encode(text)) ?? Data(), as: UTF8.self).dropFirst().dropLast()
        }
        let once = json(value)
        let twice = json(String(once))
        return [
            value, value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? value,
            formEncoded(["": value]).dropFirst().description, String(once), String(twice),
        ]
    }

    /// The uid of the first element of `outline` whose line `matching` picks.
    private static func uid(in outline: String, _ matching: (String) -> Bool) throws -> String {
        let line = try XCTUnwrap(outline.split(separator: "\n").map(String.init).first(where: matching), outline)
        return String(try XCTUnwrap(line.firstMatch(of: /\[uid=(e\d+)\]/), line).1)
    }

    /// Fails the test unless tool `name`, `fill_credential` unless named,
    /// refuses `arguments` with `expected`.
    private func assertRefused(
        _ fixture: BrowserAgentFixture, tool name: String = "fill_credential", _ arguments: [String: AgentJSON],
        _ expected: BrowserAgentFailure, file: StaticString = #filePath, line: UInt = #line
    ) async {
        do {
            let answer = try await fixture.message(name, arguments)
            XCTFail("\(name) should refuse, but answered: \(answer)", file: file, line: line)
        } catch let failure as BrowserAgentFailure {
            XCTAssertEqual(failure.message, expected.message, file: file, line: line)
        } catch {
            XCTFail("\(name) failed unexpectedly: \(error)", file: file, line: line)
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
