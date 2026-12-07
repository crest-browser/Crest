import Foundation

typealias BrowserSpaceSettingsTab = SettingsSpaceTab

// MARK: - Types

/// What a route into a Space's page asks it to do on arrival.
enum BrowserSettingsSpaceIntent: Equatable, Sendable {
    case none
    /// Put the Space's name into editing.
    case rename
    /// A Space just made: name it, then pick where its crest starts.
    case newSpace
    /// Open the page at the section a search result found.
    case reveal(SettingsSearchTarget)

    // MARK: - Variables

    /// Whether the page puts the Space's name into editing on arrival.
    var editsName: Bool {
        self == .rename || self == .newSpace
    }
}

extension SettingsSpaceTab: Identifiable {
    // MARK: - Variables

    var id: String { name }

    // MARK: - Actions - Lookup

    static func holding(_ destination: SettingsDestination) -> SettingsSpaceTab? {
        all.first { $0.destination == destination }
    }

    @MainActor
    static func provided(in state: CoreState) -> [SettingsSpaceTab] {
        state.settingsCatalog?.spaceTabs ?? []
    }

    @MainActor
    static func matching(_ query: String, locale: Locale, in state: CoreState) -> SettingsSpaceTab? {
        provided(in: state).first { tab in
            [tab.title, tab.searchTerms].contains { resource in
                var resource = resource
                resource.locale = locale
                return String(localized: resource).localizedStandardContains(query)
            }
        }
    }
}
