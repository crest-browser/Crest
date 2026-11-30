import Foundation

/// The sections of the Autofill settings page.
///
/// Passwords, passkeys, addresses and payment cards.
extension BrowserSettingsSection {
    static let passwordsSpace = BrowserSettingsSection(
        name: "passwordsSpace", title: "Space",
        searchTerms: "choose Space",
        rows: [.passwordsSpace])
    static let crestPasswords = BrowserSettingsSection(
        name: "crestPasswords", title: "Crest Passwords",
        searchTerms: "passwords credentials autofill iCloud Keychain synchronization use Crest Passwords manage",
        rows: [.useCrestPasswords, .syncWithICloudKeychain, .offerCopyToPasswords, .manageSavedPasswords])
    static let savedPasswords = BrowserSettingsSection(
        name: "savedPasswords", title: "Saved passwords",
        searchTerms:
            "saved passwords search sort import export select add password never saved sites one-time codes authenticator two-factor",
        rows: [.searchSavedPasswords, .addPassword]
    )
    static let systemPasskeys = BrowserSettingsSection(
        name: "systemPasskeys", title: "System passkeys",
        searchTerms: "passkeys system access",
        rows: [.allowPasskeys])
    static let addresses = BrowserSettingsSection(
        name: "addresses", title: "Addresses",
        searchTerms: "addresses autofill add address",
        rows: [.searchAddresses, .addAddress])
    static let paymentCards = BrowserSettingsSection(
        name: "paymentCards", title: "Payment cards",
        searchTerms: "payment cards credit card add card",
        rows: [.searchPaymentCards, .addCard])
}
