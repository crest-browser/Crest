import Foundation

/// What Crest filled into a page for agents: the username and password of
/// each saved login it filled there. A page keeps it with its mark of having
/// been filled for an agent, and both go with the page. It never describes
/// the values, so a log, a debugger or a crash report shows neither.
///
/// While the page is open, no answer to an agent holds what Crest filled: a
/// password is taken out wherever it appears, spelled as it is,
/// percent-encoded, form-encoded or escaped for JSON once or twice, and a
/// username wherever an address carries it whole as a query or fragment
/// name or value, or as its user, never inside a word such as a host name.
struct BrowserAgentFill: Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    // MARK: - Types

    /// One saved login Crest filled, with what finds it in an answer: every
    /// spelling of its password, the start of one that ends a text cut
    /// short or stands before a cut Crest marked, and every spelling of its
    /// username as a part of an address.
    private struct Login: Hashable, Sendable {
        let username: String
        let password: String
        /// The site Crest filled the login into, the only one whose pages
        /// are handed the password again, to say whether they hold it.
        let site: CredentialOrigin?
        let passwordSpellings: NSRegularExpression?
        let passwordStart: NSRegularExpression?
        let passwordCut: NSRegularExpression?
        let usernameSpellings: NSRegularExpression?

        init(username: String, password: String, site: CredentialOrigin?) {
            self.username = username
            self.password = password
            self.site = site
            let password = BrowserAgentFill.spellings(of: password)
            let username = BrowserAgentFill.spellings(of: username)
            passwordSpellings = password.isEmpty ? nil : BrowserAgentFill.expression(password.joined())
            let cut = "(?=" + NSRegularExpression.escapedPattern(for: BrowserAgentFill.cutMark) + ")"
            passwordStart =
                password.isEmpty
                ? nil : BrowserAgentFill.expression(BrowserAgentFill.start(of: password, before: #"\z"#))
            passwordCut =
                password.isEmpty ? nil : BrowserAgentFill.expression(BrowserAgentFill.start(of: password, before: cut))
            usernameSpellings =
                username.isEmpty
                ? nil
                : BrowserAgentFill.expression(
                    BrowserAgentFill.addressBefore + username.joined() + BrowserAgentFill.addressAfter)
        }

        static func == (left: Self, right: Self) -> Bool {
            left.username == right.username && left.password == right.password && left.site == right.site
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(username)
            hasher.combine(password)
        }
    }

    // MARK: - Static Variables

    /// What an answer shows where it held something Crest filled.
    static let hiddenText = "(hidden by Crest)"
    /// What ends a part of an answer Crest cut at a fixed length. A password
    /// the cut ran through leaves only its start, which no spelling of the
    /// whole finds; the mark says where to look for that start.
    static let cutMark = "…(cut)"
    /// What may stand before and after a username where an address carries
    /// it as a form would send it, or as its user: a query's or fragment's
    /// name or value, or the user before a host. A path segment is left, as
    /// a site's own addresses, such as a profile's, put it there.
    private static let addressBefore = #"(?<=[?&=#;]|//)"#
    private static let addressAfter = #"(?=[&=#;:@,\s"'<>\])\\]|$)"#

    // MARK: - Variables

    /// Each login Crest filled, once, in the order it filled them.
    private var logins: [Login] = []

    var description: String { "BrowserAgentFill(logins: \(logins.count), values: <redacted>)" }
    var debugDescription: String { description }
    var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }

    // MARK: - Initializers

    /// What Crest filled from `credential` into a page of `site`.
    init(_ credential: BrowserCredential, into site: CredentialOrigin?) {
        keep(credential, into: site)
    }

    /// What Crest filled into any of `pages`, or nil when it filled none of
    /// them for an agent.
    @MainActor init?(filling pages: some Sequence<BrowserPage>) {
        self.init(merging: pages.map(\.agentFill))
    }

    /// Everything `fills` hold, or nil when none holds anything.
    init?(merging fills: [BrowserAgentFill?]) {
        for login in fills.compactMap({ $0 }).flatMap(\.logins) where !logins.contains(login) {
            logins.append(login)
        }
        guard !logins.isEmpty else { return nil }
    }

    // MARK: - Actions - Input

    /// Whether an agent's input to `page` now would change what Crest
    /// filled: a field Crest filled for an agent's sign-in that the person
    /// hasn't edited since, or a field that holds one of these passwords.
    /// Only a page of a site Crest filled is asked, with that site's
    /// passwords alone; no other site's page is handed one.
    @MainActor func isReached(byInputTo page: BrowserPage) async -> Bool {
        let passwords = passwords(filledInto: page)
        guard !passwords.isEmpty else { return false }
        return await page.agentInputReachesFill(passwords: passwords)
    }

    // MARK: - Actions - Captures

    /// Whether `page` shows one of these passwords now: in a field, a
    /// password field's dots included, which tell its length, or as text.
    /// Only a page of a site Crest filled is asked, with that site's
    /// passwords alone; no other site's page is handed one.
    @MainActor func isShown(on page: BrowserPage) async -> Bool {
        let passwords = passwords(filledInto: page)
        guard !passwords.isEmpty else { return false }
        return await page.showsAgentFill(passwords: passwords)
    }

    /// The passwords Crest filled into pages of the site `page` shows now.
    @MainActor private func passwords(filledInto page: BrowserPage) -> [String] {
        guard let site = page.credentialSite else { return [] }
        return logins.filter { $0.site == site }.map(\.password)
    }

    // MARK: - Actions - Answers

    /// `result` as an agent may read it: its text without what Crest filled.
    func redacting(_ result: AgentToolResult) -> AgentToolResult {
        AgentToolResult(
            content: result.content.map { part in part.text.map { .text(redacting($0)) } ?? part },
            isError: result.isError)
    }

    /// `failure` as an agent may read it, without what Crest filled.
    func redacting(_ failure: BrowserAgentFailure) -> BrowserAgentFailure {
        BrowserAgentFailure(redacting(failure.message))
    }

    /// `text` without what Crest filled, each spelling of it replaced by
    /// `hiddenText`. Text that was `cutShort` also loses a password's start
    /// it ends with, which the cut left of a whole one, and any text loses
    /// one that stands before a `cutMark`. Every login is
    /// looked for in `text` as it came, so hiding one never leaves a piece
    /// of another that holds it; what overlaps is hidden as one.
    func redacting(_ text: String, cutShort: Bool = false) -> String {
        let whole = NSRange(text.startIndex..., in: text)
        var found: [(range: NSRange, hides: Bool)] = []
        for login in logins {
            var sought: [(expression: NSRegularExpression?, hides: Bool)] = []
            if !login.password.isEmpty {
                sought.append((login.passwordSpellings, true))
                sought.append((login.passwordCut, false))
                if cutShort { sought.append((login.passwordStart, false)) }
            }
            if !login.username.isEmpty { sought.append((login.usernameSpellings, true)) }
            for (expression, hides) in sought {
                // An expression that didn't compile hides all of the text,
                // which leaves nothing Crest filled behind.
                guard let expression else { return Self.hiddenText }
                found += expression.matches(in: text, range: whole).map { ($0.range, hides) }
            }
        }
        var merged: [(range: NSRange, hides: Bool)] = []
        for next in found.filter({ $0.range.length > 0 }).sorted(by: { $0.range.location < $1.range.location }) {
            if let last = merged.last, next.range.location < NSMaxRange(last.range) {
                merged[merged.count - 1] = (NSUnionRange(last.range, next.range), last.hides || next.hides)
            } else {
                merged.append(next)
            }
        }
        let redacted = NSMutableString(string: text)
        for part in merged.reversed() {
            redacted.replaceCharacters(in: part.range, with: part.hides ? Self.hiddenText : "")
        }
        return redacted as String
    }

    // MARK: - Actions - Cuts

    /// `text` no longer than `limit` characters, ending in `cutMark` when
    /// that cut it.
    static func cut(_ text: String, at limit: Int) -> String {
        text.count > limit ? String(text.prefix(limit)) + cutMark : text
    }

    /// `text` an engine handed over already cut, ending in `cutMark` when it
    /// is as long as the engine's cut at `limit` bytes leaves a text. An
    /// engine cuts without a mark, and may cut inside a character.
    static func markingCut(_ text: String, at limit: Int) -> String {
        text.utf8.count > limit - 4 && !text.hasSuffix(cutMark) ? text + cutMark : text
    }

    // MARK: - Actions - Spellings

    /// A pattern for each character of `value`, in order, that matches every
    /// spelling an answer may give it.
    private static func spellings(of value: String) -> [String] {
        value.unicodeScalars.map { scalar in
            let character = String(scalar)
            let escapedOnce = jsonEscapes(of: character)
            let escapedTwice = escapedOnce.flatMap(jsonEscapes)
            var spellings = Set(escapedOnce + escapedTwice)
            spellings.insert(character)
            var patterns = spellings.map(NSRegularExpression.escapedPattern(for:))
            patterns.append(percentEncoded(scalar))
            if scalar == " " { patterns.append(#"\+"#) }
            return "(?:" + patterns.sorted { $0.count > $1.count }.joined(separator: "|") + ")"
        }
    }

    /// The spellings JSON may give `text`: escaping only what it must, also
    /// the slash, and every character as a \u escape.
    private static func jsonEscapes(of text: String) -> [String] {
        var minimal = ""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": minimal += #"\""#
            case "\\": minimal += #"\\"#
            case "\n": minimal += #"\n"#
            case "\r": minimal += #"\r"#
            case "\t": minimal += #"\t"#
            case _ where scalar.value < 0x20: minimal += unicodeEscape(UInt16(scalar.value), uppercase: false)
            default: minimal.unicodeScalars.append(scalar)
            }
        }
        let units = Array(text.utf16)
        return [
            minimal, minimal.replacingOccurrences(of: "/", with: #"\/"#),
            units.map { unicodeEscape($0, uppercase: false) }.joined(),
            units.map { unicodeEscape($0, uppercase: true) }.joined(),
        ]
    }

    private static func unicodeEscape(_ unit: UInt16, uppercase: Bool) -> String {
        let hex = String(unit, radix: 16, uppercase: uppercase)
        return #"\u"# + String(repeating: "0", count: 4 - hex.count) + hex
    }

    /// A pattern for `scalar` percent-encoded as UTF-8, in either case.
    private static func percentEncoded(_ scalar: Unicode.Scalar) -> String {
        String(scalar).utf8.map { byte in
            let hex = String(byte, radix: 16, uppercase: true)
            let digits = hex.count == 1 ? "0" + hex : hex
            return "%" + digits.map { $0.isLetter ? "[\($0)\($0.lowercased())]" : String($0) }.joined()
        }.joined()
    }

    /// A pattern for a start of the value `spellings` spell, at least its
    /// first character, that stands right before what `end` matches.
    private static func start(of spellings: [String], before end: String) -> String {
        guard let first = spellings.first else { return "$^" }
        let rest = spellings.dropFirst().reversed().reduce("") { inner, spelling in "(?:" + spelling + inner + ")?" }
        return first + rest + end
    }

    private static func expression(_ pattern: String) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: pattern)
    }

    // MARK: - Mutators

    /// Keeps what Crest filled from `credential` into a page of `site` too.
    mutating func keep(_ credential: BrowserCredential, into site: CredentialOrigin?) {
        let login = Login(username: credential.descriptor.username, password: credential.password, site: site)
        if !logins.contains(login) { logins.append(login) }
    }
}
