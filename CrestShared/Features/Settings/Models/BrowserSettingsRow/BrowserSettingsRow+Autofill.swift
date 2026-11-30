import Foundation

/// The rows of the Autofill settings page that list themselves. Each saved
/// password, address and card is the person's own, and the list's menus and
/// selection actions belong to its list, so search finds them by their
/// section.
extension BrowserSettingsRow {
    // MARK: - Crest Passwords

    static let passwordsSpace = BrowserSettingsRow(name: "passwordsSpace", title: "Space")
    static let useCrestPasswords = BrowserSettingsRow(name: "useCrestPasswords", title: "Use Crest Passwords")
    static let syncWithICloudKeychain = BrowserSettingsRow(
        name: "syncWithICloudKeychain", title: "Sync with iCloud Keychain")
    static let offerCopyToPasswords = BrowserSettingsRow(
        name: "offerCopyToPasswords", title: "Offer a copy to Passwords")
    static let manageSavedPasswords = BrowserSettingsRow(
        name: "manageSavedPasswords", title: "Manage Saved Passwords…")

    // MARK: - Saved passwords

    /// The list's search field, with its sort and ⋯ menus.
    static let searchSavedPasswords = BrowserSettingsRow(
        name: "searchSavedPasswords", title: "Search saved passwords")
    static let addPassword = BrowserSettingsRow(name: "addPassword", title: "Add Password")

    // MARK: - Passkeys, addresses and cards

    static let allowPasskeys = BrowserSettingsRow(name: "allowPasskeys", title: "Allow Crest to Use Passkeys…")
    static let searchAddresses = BrowserSettingsRow(name: "searchAddresses", title: "Search addresses")
    static let addAddress = BrowserSettingsRow(name: "addAddress", title: "Add Address")
    static let searchPaymentCards = BrowserSettingsRow(name: "searchPaymentCards", title: "Search payment cards")
    static let addCard = BrowserSettingsRow(name: "addCard", title: "Add Card")
}
