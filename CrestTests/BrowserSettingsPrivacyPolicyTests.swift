import XCTest

@testable import Crest

@MainActor
final class BrowserSettingsPrivacyPolicyTests: XCTestCase {
    func testSearchPageRestrictsEditsAndRequiresNativeConfirmation() throws {
        let browser = BrowserStore(seed: .preview)
        var confirmation: SettingsConfirmedCommit?
        let page = BrowserSettingsPageSession(
            browser: browser, destination: .search, icon: {}, more: {}, peek: nil, confirm: { confirmation = $0 })
        func edit(_ intent: any Intent) throws -> Data {
            var writer = WireWriter()
            intent.encodeIntent(into: &writer)
            return try page.respond(to: .edit, data: Data(writer.bytes))
        }

        XCTAssertThrowsError(
            try edit(SetAppPreferenceSwitch(workspaceID: UUID(), choice: .showsPaletteReasons, isOn: false)))
        XCTAssertThrowsError(
            try edit(
                SetAppPreferenceSwitch(workspaceID: browser.family.workspaceID, choice: .offersTranslation, isOn: false)
            ))
        XCTAssertThrowsError(try edit(ResetDeviceAppearance()))
        XCTAssertThrowsError(try page.respond(to: .request, data: Data()))
        XCTAssertNil(confirmation)
        XCTAssertTrue(try edit(ResetSearchProviders()).isEmpty)
        XCTAssertTrue(confirmation?.intent is ResetSearchProviders)
    }

    func testCredentialMetadataLoadsOnlyWhilePrivateSpaceIsUnlocked() async throws {
        var session = SessionState.Seed.preview
        session.spaces[0].settings.accessPolicy = .deviceOwnerAuthentication
        let space = session.spaces[0]
        let browser = BrowserStore(
            seed: session,
            credentialVault: InMemoryCredentialVault()
        )
        let url = try XCTUnwrap(URL(string: "https://accounts.example.com/sign-in"))
        _ = try await browser.passwords.saveCredential(
            username: "private-user",
            password: "private-secret",
            for: url,
            in: space.id
        )
        let access = BrowserSpaceAccessController(
            authenticator: SettingsPrivacyAuthenticatorStub(result: true)
        )
        browser.attachSpaceAccess(access)
        let credentials = BrowserCredentialSpaceStore(browser: browser)

        await credentials.load(in: space.id, accessController: access)

        XCTAssertTrue(credentials.descriptors.isEmpty)

        let unlocked = await access.unlock(try XCTUnwrap(browser.spaceModel(space.id)))

        XCTAssertTrue(unlocked)
        await credentials.load(in: space.id, accessController: access)

        XCTAssertEqual(credentials.descriptors.map(\.username), ["private-user"])

        access.lock(space.id)
        await credentials.load(in: space.id, accessController: access)

        XCTAssertTrue(credentials.descriptors.isEmpty)
    }

}

@MainActor
private final class SettingsPrivacyAuthenticatorStub: BrowserDeviceAuthenticating {
    let result: Bool

    init(result: Bool) {
        self.result = result
    }

    func authenticate(reason: String) async throws -> Bool {
        result
    }
}
