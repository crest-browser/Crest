import Foundation

#if os(macOS)
    import AppKit
#elseif os(iOS)
    import UIKit
#endif

/// The host operations and shortcut labels that the core cannot present itself.
@MainActor
struct BrowserCommandPaletteCommandRegistry {
    // MARK: - Static Variables

    private static var aliasesByLocale: [Locale: PaletteTextAliases] = [:]

    // MARK: - Variables

    var shortcut: (ShortcutCommand) -> BrowserShortcut? = { _ in nil }
    var perform: (ShortcutCommand) -> Bool
    var openSettings: (BrowserSettingsDestination) -> Bool = { _ in false }
    var switchSpace: (UUID) -> Bool = { _ in false }
    var reopenArchivedTab: (UUID) -> Bool = { _ in false }
    var copy: (String) -> Void = { _ in }
    var resolveExternalApplication: (URL) -> String? = { Self.defaultResolveExternalApplication($0) }
    var openExternalURL: (URL, @escaping @MainActor (Bool) -> Void) -> Void = {
        Self.defaultOpenExternalURL($0, completion: $1)
    }

    // MARK: - Actions - External Applications

    #if os(macOS)
        /// The display name of the application registered to open `url`, or nil
        /// when no handler is installed.
        static func defaultResolveExternalApplication(_ url: URL) -> String? {
            guard let appURL = NSWorkspace.shared.urlForApplication(toOpen: url) else { return nil }
            let name = FileManager.default.displayName(atPath: appURL.path)
            let stripped = name.hasSuffix(".app") ? String(name.dropLast(4)) : name
            return stripped.isEmpty ? nil : stripped
        }

        /// Hands `url` directly to macOS.
        static func defaultOpenExternalURL(_ url: URL, completion: @escaping @MainActor (Bool) -> Void) {
            completion(NSWorkspace.shared.open(url))
        }
    #elseif os(iOS)
        /// iOS restricts scheme queries via `LSApplicationQueriesSchemes`, so
        /// the core qualifies external URLs syntactically instead.
        static func defaultResolveExternalApplication(_ url: URL) -> String? {
            nil
        }

        /// Hands `url` directly to iOS and reports whether an app accepted it.
        static func defaultOpenExternalURL(_ url: URL, completion: @escaping @MainActor (Bool) -> Void) {
            UIApplication.shared.open(url, options: [:]) { opened in
                Task { @MainActor in completion(opened) }
            }
        }
    #else
        static func defaultResolveExternalApplication(_ url: URL) -> String? { nil }
        static func defaultOpenExternalURL(_ url: URL, completion: @escaping @MainActor (Bool) -> Void) {
            completion(false)
        }
    #endif

    // MARK: - Actions - Localization

    /// Supplies localized spellings for catalog identities. Ranking and availability belong to the core.
    static func aliases(for locale: Locale) -> PaletteTextAliases {
        if let cached = aliasesByLocale[locale] { return cached }

        let commands = ShortcutCommand.all.filter(\.offersInPalette).map { command in
            PaletteCommandAlias(
                command: command, title: command.title(locale: locale),
                sectionTitle: command.section.title(locale: locale))
        }
        let destinations = Dictionary(uniqueKeysWithValues: BrowserSettingsDestination.all.map { ($0.name, $0) })
        let settings = SettingsDestination.all.compactMap { identity -> PaletteSettingsAlias? in
            guard let destination = destinations[identity.name] else { return nil }
            return PaletteSettingsAlias(
                destination: identity, title: localized(destination.title, in: locale),
                terms: [destination.subtitle, destination.searchTerms].map { localized($0, in: locale) }
                    .joined(separator: " "))
        }
        let aliases = PaletteTextAliases(commands: commands, settings: settings)
        aliasesByLocale[locale] = aliases
        return aliases
    }

    private static func localized(_ resource: LocalizedStringResource, in locale: Locale) -> String {
        var resource = resource
        resource.locale = locale
        return String(localized: resource)
    }
}
