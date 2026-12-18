import Foundation

/// Signing an agent in with a login the person saved in Crest Passwords,
/// which Crest fills itself, so the agent never reads the password. Crest
/// focuses the sign-in field the agent named, which raises a fill request
/// only this sign-in fills and that opens no popup for the person, and fills
/// the login the person chooses, asking every time, though not again for a
/// site they declined until the agent disconnects. It works only while the
/// person lets agents sign in in the tab's Space, which then runs none of
/// their scripts, which could read what was filled, and only on a page Crest
/// shows as secure, in its own form that sends the password back to it by
/// POST, in a Space whose Crest Passwords fills. Once the person lets agents
/// run scripts in a Space, Crest lets go of every page there it filled for an
/// agent.
extension BrowserMacAgents {
    // MARK: - Types

    private struct SignIn: Decodable {
        let tab: UUID
        let uid: String
    }

    /// Where a sign-in form would send what it holds: to `action`, in the
    /// body of a POST when `posts`.
    private struct Submission: Decodable {
        let action: String
        let posts: Bool
    }

    /// Where the field the agent focused is in the viewport, in CSS pixels,
    /// whether it took the focus, and where its form would send it.
    private struct FocusedField: Decodable {
        let x: Double
        let y: Double
        let focused: Bool
        let submissions: [Submission]
    }

    /// Where the form of the field the agent named would send it now.
    private struct SignInForm: Decodable {
        let submissions: [Submission]
    }

    // MARK: - Static Variables

    /// How long the page is given to report the focus Crest gives the field
    /// the agent named.
    private static let fillRequestTimeout = Duration.seconds(2)

    // MARK: - Actions - Sign-in

    func fillCredential(_ call: BrowserAgentCall) async throws(BrowserAgentFailure) -> AgentToolResult {
        let signIn = try call.arguments(SignIn.self)
        return try await serially(on: signIn.tab) { () async throws(BrowserAgentFailure) -> AgentToolResult in
            // No login fills while a page an agent ran a script in is left
            // where agents may sign in, even before Settings' change reaches
            // the agents: code the script left could read the password. A
            // page let go of closes on the main actor's next turn.
            if self.letGoOfPagesAgentsScripted() { await Task.yield() }
            // A tab or uid the agent can't use gets the answer every tool
            // gives; every refusal before the person is asked is one answer.
            let page = try await self.settledPage(for: signIn.tab, call)
            // A site the person declined in this Space isn't asked about
            // again until the agent disconnects, nor is its page touched.
            if let origin = Self.origin(of: page), call.link.declinedSignIns[page.spaceID]?.contains(origin) == true {
                throw .signInDeclined
            }
            guard try await self.run(BrowserAgentPageScript.locate(signIn.uid), on: page)["error"] == nil else {
                throw .unknownElement(signIn.uid)
            }
            try self.allowsSignIn(inTab: signIn.tab)
            try self.fillsPasswords(on: page)
            // Who asks and in which Space is settled before anything about
            // the site, so no answer after it tells a saved login apart.
            let agentName = try self.allowedName(of: try self.connectedSession(call))
            guard let spaceName = try self.reach(call).spaces.first(where: { $0.spaceID == page.spaceID })?.name
            else { throw .signInUnavailable }
            let request = try await self.signInRequest(for: signIn.uid, on: page)
            // The request goes with the sign-in, however it ends.
            defer {
                if page.credentialFillRequest?.id == request.id { page.dismissCredentialFillRequest() }
            }
            try self.check(request, on: page)
            let logins = await self.savedLogins(for: request, on: page)
            guard !logins.isEmpty else { throw .signInUnavailable }
            // Too many questions waiting gets the answer every refusal before
            // the question gets, which says nothing of a saved login.
            let answer: UUID?
            do {
                answer = try await self.approvals.approve(
                    BrowserAgentSignIn(
                        agentName: agentName, site: request.origin.host, spaceName: spaceName, logins: logins),
                    for: ObjectIdentifier(call.link),
                    unless: { call.link.declinedSignIns[page.spaceID]?.contains(request.origin) == true },
                    declining: { call.link.declinedSignIns[page.spaceID, default: []].insert(request.origin) })
            } catch {
                throw .signInUnavailable
            }
            guard let chosen = answer else { throw .signInDeclined }
            // The person may stop allowing it, lock the Space or use the form
            // themselves while asked.
            try self.allowsSignIn(inTab: signIn.tab)
            guard try self.page(for: signIn.tab, call) === page, page.credentialFillRequest?.id == request.id else {
                throw .signInChanged
            }
            try self.fillsPasswords(on: page)
            let form = try await self.run(BrowserAgentPageScript.signInForm(signIn.uid), on: page)
            guard form["error"] == nil, let reading = try? form.decoded(as: SignInForm.self),
                Self.keepsHome(reading.submissions, on: page)
            else { throw .signInChanged }
            guard logins.contains(where: { $0.id == chosen }),
                let credential = try? await self.application.browser.credential(id: chosen, in: page.spaceID)
            else { throw .signInChanged }
            // The page is marked, keeping what Crest fills, before the password
            // reaches it, in the same turn as the last check, so scripts
            // allowed from now on find it. The agent's use of the tab may
            // have ended while the login loaded.
            try self.allowsSignIn(inTab: signIn.tab)
            guard try self.page(for: signIn.tab, call) === page, page.credentialFillRequest?.id == request.id,
                !page.ranAgentScript
            else { throw .signInChanged }
            page.keepAgentFill(credential)
            do {
                try await page.fillCredential(credential, for: request.id)
            } catch {
                throw .signInChanged
            }
            self.note(.filledPassword, request.origin.host, call)
            return .message("Filled the saved login. Crest doesn’t give you its password.")
        }
    }

    /// Refuses unless the person lets agents sign in with saved passwords in
    /// tab `tabID`'s Space now and doesn't let them run scripts in its pages,
    /// which could read a filled password. The core never keeps both on in a
    /// Space; this checks again.
    private func allowsSignIn(inTab tabID: UUID) throws(BrowserAgentFailure) {
        guard signsIn(inTab: tabID) else { throw .signInUnavailable }
        guard !runsScripts(inTab: tabID) else { throw .signInUnavailable }
    }

    /// Refuses unless Crest Passwords fills on `page`: on in its Space, not
    /// left to an extension, and on a page Crest shows as secure, as the
    /// address field's padlock does. A page reached past a certificate
    /// warning, or with content that wasn't delivered securely, isn't.
    private func fillsPasswords(on page: BrowserPage) throws(BrowserAgentFailure) {
        guard page.isCredentialAccessEnabled,
            let access = try? application.browser.credentialAccess(.fill, in: page.spaceID), access.refusal == nil
        else { throw .signInUnavailable }
        guard !page.credentialState.passwordsHandledElsewhere else { throw .signInUnavailable }
        guard page.live.security.isSecure else { throw .signInUnavailable }
    }

    /// The request Crest raises for the agent's sign-in by focusing the
    /// field `uid` names, as a person's click on it would, which shows the
    /// person no popup; never one made before.
    private func signInRequest(for uid: String, on page: BrowserPage) async throws(BrowserAgentFailure)
        -> BrowserCredentialFillRequest
    {
        let deadline = ContinuousClock.now + Self.fillRequestTimeout
        return try await page.raisingAgentSignIn(by: deadline) {
            () async throws(BrowserAgentFailure) -> BrowserCredentialFillRequest in
            let answer = try await self.run(BrowserAgentPageScript.focusSignIn(uid), on: page)
            guard answer["error"] == nil, let field = try? answer.decoded(as: FocusedField.self) else {
                throw .unknownElement(uid)
            }
            page.pointAgent(at: PagePoint(x: field.x, y: field.y), presses: true)
            guard field.focused else { throw .signInUnavailable }
            guard Self.keepsHome(field.submissions, on: page) else { throw .signInUnavailable }
            repeat {
                if let request = page.credentialFillRequest, request.isAgentSignIn { return request }
                try? await Task.sleep(for: .milliseconds(50))
            } while ContinuousClock.now < deadline
            throw .signInUnavailable
        }
    }

    /// Refuses a request a saved login doesn't fill, or one that isn't for
    /// the tab's own page, such as a frame's from another site, or that
    /// Crest Passwords doesn't fill for its origin.
    private func check(_ request: BrowserCredentialFillRequest, on page: BrowserPage) throws(BrowserAgentFailure) {
        guard request.takesSavedLogin else { throw .signInUnavailable }
        guard !request.isCrossOriginFrame, request.origin == request.topLevelOrigin,
            Self.origin(of: page) == request.topLevelOrigin
        else { throw .signInUnavailable }
        guard request.origin.isSecure else { throw .signInUnavailable }
        guard let access = try? application.browser.credentialAccess(.fill, in: page.spaceID, origin: request.origin),
            access.refusal == nil
        else { throw .signInUnavailable }
    }

    /// The logins `page`'s own Space keeps for exactly the request's site,
    /// which are the ones its fill takes: a login that only names the site
    /// among others or spells it another way, or that another Space of its
    /// group keeps, is left out.
    private func savedLogins(for request: BrowserCredentialFillRequest, on page: BrowserPage) async
        -> [CredentialDescriptor]
    {
        let suggestions = try? await application.browser.credentialSuggestions(for: request.origin, in: page.spaceID)
        return (suggestions ?? []).filter { $0.spaceID == page.spaceID && $0.origin == request.origin }
    }

    /// Whether a form that would send what it holds as `submissions` keeps
    /// a password to `page`'s own site and out of any address: each goes to
    /// the page's origin, in the body of a POST. A form without a method
    /// sends by GET. A field outside a form has no submission to check,
    /// since only the page's script could send it, and so keeps nothing.
    private static func keepsHome(_ submissions: [Submission], on page: BrowserPage) -> Bool {
        guard let origin = origin(of: page), !submissions.isEmpty else { return false }
        return submissions.allSatisfy { submission in
            submission.posts && URL(string: submission.action).flatMap(CredentialOrigin.init(url:)) == origin
        }
    }

    /// The origin of the document `page` shows now.
    private static func origin(of page: BrowserPage) -> CredentialOrigin? {
        page.live.url.flatMap(URL.init(string:)).flatMap(CredentialOrigin.init(url:))
    }

    // MARK: - Actions - Filled pages

    /// What Crest filled for agents into the pages of tab `tabID`'s Space
    /// group, as `letGoOfPagesFilledForAgents` finds the group of each, or
    /// nil when it filled none there.
    func agentFill(inGroupOfTab tabID: UUID) -> BrowserAgentFill? {
        let group = choosingSpace(ofTab: tabID)
        return BrowserAgentFill(
            filling: application.pages.runtimeStore.runtimes.compactMap { filledTab, runtime in
                runtime.page.isFilledForAgent && choosingSpace(ofTab: filledTab) == group ? runtime.page : nil
            })
    }

    /// What Crest filled for agents into any page, which an answer about no
    /// one tab, such as a list of tabs or of history, could describe.
    func agentFill() -> BrowserAgentFill? {
        BrowserAgentFill(filling: application.pages.runtimeStore.runtimes.values.map(\.page))
    }

    /// What Crest filled for agents into a page the answer of `tool` to
    /// `call` could describe: one of its tab's Space group, or any page for
    /// a tool that takes no tab or a call that names none. A `tab` passed to
    /// a tool that takes none says nothing of what its answer describes.
    func agentFill(answering call: BrowserAgentCall, of tool: AgentToolDefinition) -> BrowserAgentFill? {
        guard tool.arguments.contains(where: { $0.name == "tab" }),
            let tabID = call.arguments["tab"]?.string.flatMap(UUID.init(uuidString:))
        else { return agentFill() }
        return agentFill(inGroupOfTab: tabID)
    }

    /// Refuses an agent's input to `page` of tab `tabID` that would change
    /// what Crest filled for agents in the tab's Space group: a field Crest
    /// filled for an agent's sign-in that the person hasn't edited since, or
    /// one that holds a password Crest filled. The person's edit makes a
    /// field theirs, and agents may change it from then on. Input that is
    /// only a `newLine` is refused in a text area or editable text alone,
    /// where it would split what the field holds.
    func refuseChangingAgentFill(
        on page: BrowserPage, tab tabID: UUID, newLine: Bool = false
    ) async throws(BrowserAgentFailure) {
        guard let fill = agentFill(inGroupOfTab: tabID) else { return }
        if await fill.isReached(byInputTo: page, newLine: newLine) { throw .filledField }
    }

    /// Lets go of each tab's page Crest filled a saved login into for an
    /// agent, keeping the tab's history, once agents may run scripts in the
    /// tab's Space: a script could read what was filled, in the page or in the
    /// copy the back-forward cache keeps, which Back restores, once the page
    /// went on. Reloading the page would leave that copy. A page whose tab no
    /// Space of the person's own session holds goes too, and one in another
    /// Space stays. A tab a window shows opens again from its history at once;
    /// any other opens when it is next shown or used. True when it let go of
    /// any, whose engine closes it on the main actor's next turn.
    @discardableResult
    func letGoOfPagesFilledForAgents() -> Bool {
        let scriptSpaces = core.state.agentPreferences.scriptSpaceIDs
        return letGoOfPages { tabID, page in
            page.isFilledForAgent && (self.choosingSpace(ofTab: tabID).map(scriptSpaces.contains) ?? true)
        }
    }

    /// Lets go of each tab's page an agent ran a script in, keeping the
    /// tab's history, once agents may sign in with saved passwords in the
    /// tab's Space: a timer or listener the script left would read a
    /// password Crest fills there. A page in a Space where agents don't sign
    /// in stays. True when it let go of any, as
    /// `letGoOfPagesFilledForAgents` does.
    @discardableResult
    func letGoOfPagesAgentsScripted() -> Bool {
        let signInSpaces = core.state.agentPreferences.signInSpaceIDs
        return letGoOfPages { tabID, page in
            page.ranAgentScript && (self.choosingSpace(ofTab: tabID).map(signInSpaces.contains) ?? false)
        }
    }

    /// Lets go of the page of each tab `goes` names, keeping the tab's
    /// history; a tab a window shows opens again from it at once. True when
    /// it let go of any.
    private func letGoOfPages(where goes: (UUID, BrowserPage) -> Bool) -> Bool {
        let store = application.pages.runtimeStore
        let going = Set(store.runtimes.compactMap { tabID, runtime in goes(tabID, runtime.page) ? tabID : nil })
        guard !going.isEmpty else { return false }
        var seen = Set<ObjectIdentifier>()
        let showing = ([application.pages] + store.registeredPools).filter { pool in
            seen.insert(ObjectIdentifier(pool)).inserted && !going.isDisjoint(with: pool.presentedTabIDs)
        }
        for tabID in going { store.host.unloadPage(for: tabID) }
        for pool in showing { pool.select() }
        return true
    }
}
