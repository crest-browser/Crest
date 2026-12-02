import Foundation

/// How accepting a completion edits the field: the suffix is typed after what
/// was typed when the accepted text only adds to it; otherwise the accepted
/// text, which names its scheme, replaces the field.
extension AddressCompletion {
    // MARK: - Variables

    var completedQuery: String { typed + suffix }

    var insertionText: String { accepted.utf16.elementsEqual(completedQuery.utf16) ? suffix : accepted }

    var insertionRange: NSRange {
        accepted.utf16.elementsEqual(completedQuery.utf16)
            ? NSRange(location: typed.utf16.count, length: 0)
            : NSRange(location: 0, length: typed.utf16.count)
    }

}

extension AddressContinuation {
    // MARK: - Actions - Typing

    /// This completion for `text`: itself when `text` is what it completes,
    /// the rest of its suffix when `text` types further into that suffix, or
    /// nil when `text` leaves it or types all of it. The field keeps showing
    /// it while the core ranks the new text, so a keystroke that still
    /// matches never blanks it. As the core compares UTF-16 code units, the
    /// scheme and host match in any case and the path only exactly, so a
    /// path typed in another Unicode form leaves the completion.
    func continued(to text: String) -> AddressCompletion? {
        let typedUnits = Array(completion.typed.utf16)
        let textUnits = Array(text.utf16)
        if textUnits == typedUnits { return completion }
        guard textUnits.starts(with: typedUnits) else { return nil }
        let completed = Array(completion.completedQuery.utf16)
        guard textUnits.count < completed.count else { return nil }
        for position in typedUnits.count..<textUnits.count {
            let unit = textUnits[position]
            let expected = completed[position]
            let matches = position < foldedThrough ? Self.sameIgnoringCase(unit, expected) : unit == expected
            guard matches else { return nil }
        }
        return AddressCompletion(
            typed: text, suffix: String(decoding: completed[textUnits.count...], as: UTF16.self),
            accepted: completion.accepted)
    }

    /// Whether two code units are the same once each is lowercased on its
    /// own, as the core lowercases a host; a surrogate matches only itself.
    private static func sameIgnoringCase(_ unit: UTF16.CodeUnit, _ other: UTF16.CodeUnit) -> Bool {
        if unit == other { return true }
        guard let scalar = Unicode.Scalar(unit), let otherScalar = Unicode.Scalar(other) else { return false }
        return String(scalar).lowercased() == String(otherScalar).lowercased()
    }
}
