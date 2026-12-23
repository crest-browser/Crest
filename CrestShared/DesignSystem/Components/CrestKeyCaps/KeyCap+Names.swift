import Foundation

extension KeyCap {
    // MARK: - Actions - Names

    /// What the key's box says: its glyph or character, or its name where
    /// neither stands for it.
    func displayString(locale: Locale = .current) -> String {
        text ?? name?.title.map { BrowserShortcutLocalization.string($0, locale: locale) } ?? ""
    }

    /// How assistive technology reads the key: its name, or the letter or
    /// digit it types.
    func spokenDescription(locale: Locale = .current) -> String {
        name.map { BrowserShortcutLocalization.string($0.spokenName, locale: locale) } ?? text ?? ""
    }
}

extension [KeyCap] {
    // MARK: - Actions - Names

    /// The keys as one run of text, for a sentence that names them.
    func displayString(locale: Locale = .current) -> String {
        map { $0.displayString(locale: locale) }.joined()
    }

    /// How assistive technology reads the keys together.
    func spokenDescription(locale: Locale = .current) -> String {
        map { $0.spokenDescription(locale: locale) }.joined(separator: " ")
    }
}
