import Foundation

/// The rows of the Ad blocking settings page that list themselves. Each
/// filter list and each site with blocking off is the person's own or the
/// catalog's, so search finds them by their section.
extension BrowserSettingsRow {
    static let blockingLevel = BrowserSettingsRow(
        name: "blockingLevel", title: "Blocking", choices: ContentBlockingLevel.all.map(\.title))
    static let filterListsUpdated = BrowserSettingsRow(name: "filterListsUpdated", title: "Updated")
    static let addFilterList = BrowserSettingsRow(name: "addFilterList", title: "Add List")
    static let searchBlockingSites = BrowserSettingsRow(name: "searchBlockingSites", title: "Search Sites")
    /// The editor of the person's own rules, with its Save and Revert.
    static let customFilterRules = BrowserSettingsRow(name: "customFilterRules", title: "My Filters")
}
