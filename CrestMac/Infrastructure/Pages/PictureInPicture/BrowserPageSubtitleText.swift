import Foundation

/// The Page Subtitles a page shows now: its lines, each a list of runs of
/// text with the colour and the italic, bold and underline the page draws
/// them with. Holds at most 500 UTF-16 units of text in at most 64 runs, as
/// the bridge caps them, and never an empty run or line.
struct BrowserPageSubtitleText: Equatable, Sendable {
    // MARK: - Static Variables

    /// The most text, in UTF-16 units, and the most runs the lines hold.
    static let maximumLength = 500
    static let maximumRuns = 64
    static let none = BrowserPageSubtitleText(lines: [])

    // MARK: - Types

    /// A run's text colour as the page's CSS gives it, its red, green and
    /// blue from 0 to 255 and its alpha from 0 to 1.
    struct Color: Equatable, Sendable {
        // MARK: - Static Variables

        /// The space and tab a browser may put around a colour's components.
        /// Other whitespace, such as a no-break space, makes it no colour.
        private static let separators = CharacterSet(charactersIn: " \t")

        // MARK: - Variables

        let red: Int
        let green: Int
        let blue: Int
        let alpha: Double

        // MARK: - Initializers

        init(red: Int, green: Int, blue: Int, alpha: Double = 1) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }

        /// Reads `rgb(r, g, b)` or `rgba(r, g, b, a)`, the forms a browser
        /// gives an inline colour in, with whole channels from 0 to 255 and
        /// an alpha from 0 to 1. Anything else is no colour.
        init?(css: String) {
            let channels: Substring
            let hasAlpha: Bool
            if css.hasPrefix("rgba("), css.hasSuffix(")") {
                channels = css.dropFirst(5).dropLast()
                hasAlpha = true
            } else if css.hasPrefix("rgb("), css.hasSuffix(")") {
                channels = css.dropFirst(4).dropLast()
                hasAlpha = false
            } else {
                return nil
            }
            let parts = channels.split(separator: ",", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: Self.separators) }
            guard parts.count == (hasAlpha ? 4 : 3),
                let red = Self.channel(parts[0]), let green = Self.channel(parts[1]),
                let blue = Self.channel(parts[2])
            else { return nil }
            let alpha: Double
            if hasAlpha {
                guard let value = Self.alpha(parts[3]) else { return nil }
                alpha = value
            } else {
                alpha = 1
            }
            self.init(red: red, green: green, blue: blue, alpha: alpha)
        }

        // MARK: - Actions - Parsing

        private static func channel(_ text: String) -> Int? {
            guard !text.isEmpty, text.allSatisfy(Self.isDigit), let value = Int(text), (0...255).contains(value)
            else { return nil }
            return value
        }

        private static func isDigit(_ character: Character) -> Bool {
            character.isASCII && character.isNumber
        }

        private static func alpha(_ text: String) -> Double? {
            guard !text.isEmpty, !text.hasSuffix("."), text.allSatisfy({ Self.isDigit($0) || $0 == "." }),
                let value = Double(text), (0...1).contains(value)
            else { return nil }
            return value
        }
    }

    /// Text drawn in one style.
    struct Run: Equatable, Sendable {
        let text: String
        let color: Color?
        let italic: Bool
        let bold: Bool
        let underline: Bool

        init(text: String, color: Color? = nil, italic: Bool = false, bold: Bool = false, underline: Bool = false) {
            self.text = text
            self.color = color
            self.italic = italic
            self.bold = bold
            self.underline = underline
        }
    }

    // MARK: - Variables

    let lines: [[Run]]

    var isEmpty: Bool { lines.isEmpty }

    /// The lines as plain text, one per line break.
    var plainText: String {
        lines.map { $0.map(\.text).joined() }.joined(separator: "\n")
    }

    // MARK: - Initializers

    /// Keeps `lines` up to the caps, dropping empty runs and lines, cutting
    /// the last run kept short without splitting a surrogate pair and dropping
    /// the rest.
    init(lines: [[Run]]) {
        var room = Self.maximumLength
        var count = Self.maximumRuns
        var kept: [[Run]] = []
        lines: for line in lines {
            var runs: [Run] = []
            for run in line where !run.text.isEmpty {
                guard room > 0, count > 0 else { break }
                let text = Self.prefix(run.text, utf16Length: room)
                room = text.utf16.count < run.text.utf16.count ? 0 : room - text.utf16.count
                guard !text.isEmpty else { break }
                runs.append(
                    Run(text: text, color: run.color, italic: run.italic, bold: run.bold, underline: run.underline))
                count -= 1
            }
            if !runs.isEmpty { kept.append(runs) }
            guard room > 0, count > 0 else { break lines }
        }
        self.lines = kept
    }

    /// Plain lines, one per line break, each one run in no style of its own.
    init(plain text: String) {
        self.init(lines: text.split(separator: "\n").map { [Run(text: String($0))] })
    }

    // MARK: - Actions - Caps

    /// The longest start of `text` that fits in `utf16Length` units without
    /// splitting a character's surrogate pair.
    private static func prefix(_ text: String, utf16Length: Int) -> String {
        let units = text.utf16
        guard units.count > utf16Length else { return text }
        var end = units.index(units.startIndex, offsetBy: utf16Length)
        if end.samePosition(in: text.unicodeScalars) == nil { end = units.index(before: end) }
        return String(text.unicodeScalars[..<end])
    }
}
