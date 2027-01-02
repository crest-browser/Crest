import Foundation

/// Shared page behavior owned once for both macOS (`BrowserPage`) and
/// iOS/iPadOS (`MobileBrowserPage`).
extension BrowserPlatformPage {
    // MARK: - Actions - Navigation & Popups

    /// Records that web content opened this page and that WebKit still owes it a
    /// navigation. Only a page owner adopting a popup calls this.
    func markOpenedAsPopup() {
        wasOpenedAsPopup = true
        isAwaitingPopupNavigation = true
    }

    func load(_ url: URL) {
        load(URLRequest(url: url))
    }

    // MARK: - Actions - Sharing & Links

    /// The page's address as copying or sharing it hands it out.
    var linkToCopy: BrowserCopiedLink? {
        guard let url = live.documentURL else { return nil }
        let link = downloadCenter.core.linkToCopy(url, title: live.title)
        return link.url == nil ? nil : link
    }

    /// Copies the page's address, without its trackers while Super Copy is on.
    @discardableResult
    func copyPageLink() -> Bool {
        BrowserPageLinkClipboard.copy(linkToCopy)
    }

    // MARK: - Actions - Content Blocking

    /// Lets the person point at an element of the page to block on its site
    /// from now on, starting from what they last right-clicked when
    /// `fromContextMenu`. Answers whether the picker started.
    @discardableResult
    func pickElementToBlock(fromContextMenu: Bool = false) async -> Bool {
        await cosmeticFilters?.pickElement(fromContextMenu: fromContextMenu) ?? false
    }

    // MARK: - Actions - Credentials & Autofill

    var isCredentialAccessEnabled: Bool { credentialSession.isEnabled }
    var credentialFillRequest: BrowserCredentialFillRequest? { credentialState.fillRequest }
    var credentialSaveCandidate: BrowserCredentialSaveCandidate? { credentialState.saveCandidate }
    var credentialHeldSaveCandidate: BrowserCredentialSaveCandidate? { credentialState.heldSaveCandidate }
    var autofillSaveCandidate: BrowserAutofillSaveCandidate? { credentialState.autofillSaveCandidate }
    var credentialKeyPress: BrowserCredentialKeyPress? { credentialState.keyPress }

    /// The login the page last filled, whose code a code step offers first.
    var lastFilledCredentialID: UUID? { credentialState.lastFilledCredentialID }

    func dismissAutofillSaveCandidate() {
        credentialState.dismissAutofillSaveCandidate()
    }

    func dismissCredentialFillRequest() {
        credentialState.dismissFillRequest()
    }

    /// Closes the fill popup as the person asked, and keeps it closed until
    /// they leave its field.
    func closeCredentialPopup() {
        let target = credentialState.fillRequest.flatMap { credentialState.fillTarget(for: $0.id) }
        credentialState.dismissFillRequest()
        guard let target, let evaluate = credentialEvaluator else { return }
        Task { @MainActor in await credentialSession.keepClosed(at: target, evaluate: evaluate) }
    }

    func dismissCredentialSaveCandidate() {
        credentialState.dismissSaveCandidate()
    }

    /// Not Now: the offer goes, and the key in the address field keeps it.
    func declineCredentialSaveCandidate() {
        credentialState.holdSaveCandidate()
    }

    func reofferCredentialSaveCandidate() {
        credentialState.reofferHeldSaveCandidate()
    }

    func setCredentialAccessEnabled(_ isEnabled: Bool) {
        credentialSession.setEnabled(isEnabled)
    }

    func fillCredential(_ credential: BrowserCredential, for requestID: UUID) async throws {
        guard let evaluate = credentialEvaluator else { throw CredentialVaultError.refused(.managerOff) }
        try await credentialSession.fill(credential, for: requestID, evaluate: evaluate)
    }

    func fillAutofillValues(_ values: [BrowserAutofillValue], for requestID: UUID) async throws {
        guard let evaluate = credentialEvaluator else { throw CredentialVaultError.refused(.managerOff) }
        try await credentialSession.fillValues(values, for: requestID, evaluate: evaluate)
    }

    func fillGeneratedPassword(_ password: String, for requestID: UUID) async throws {
        guard let evaluate = credentialEvaluator else { throw CredentialVaultError.refused(.managerOff) }
        try await credentialSession.fillGeneratedPassword(password, for: requestID, evaluate: evaluate)
    }

    func credentialFormUsername(for requestID: UUID) async -> String? {
        guard let evaluate = credentialEvaluator else { return nil }
        return await credentialSession.currentUsername(for: requestID, evaluate: evaluate)
    }

    func holdCredentialKeys(_ hold: Bool, for requestID: UUID) async {
        guard let evaluate = credentialEvaluator else { return }
        await credentialSession.holdKeys(hold, for: requestID, evaluate: evaluate)
    }
}
