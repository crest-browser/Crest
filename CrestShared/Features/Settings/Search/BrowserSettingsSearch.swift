import Observation
import SwiftUI

/// Every section the Settings search field can open, as the core lists them
/// for one workspace and the Space a window shows, kept current as Crest's
/// state changes, and the sections a query finds among those the shell draws
/// just now.
@MainActor @Observable
final class BrowserSettingsSearch {
    // MARK: - Types

    @MainActor @Observable
    fileprivate final class Answer {
        // MARK: - Variables

        let question: SettingsSearchIndex
        var entries: [SettingsSearchEntry]

        // MARK: - Initializers

        init(_ question: SettingsSearchIndex, entries: [SettingsSearchEntry]) {
            self.question = question
            self.entries = entries
        }
    }

    // MARK: - Variables

    private let core: CrestCore
    private var answer: Answer?

    // MARK: - Initializers

    init(core: CrestCore) {
        self.core = core
    }

    // MARK: - Actions - Reading

    /// The operating-system features the shell's Settings pages tell the
    /// core they offer, which decide rows such as automatic translation and
    /// 120 frames a second, so search lists the rows the pages draw.
    static func systemFeatures(browser: BrowserStore) -> [OperatingSystemFeature] {
        (BrowserPageTranslation.canTranslateAutomatically ? [.automaticTranslation] : [])
            + BrowserEngineRegistration.featureFlagsSystemFeatures(browser: browser)
    }

    /// Lists the sections `question` names, and keeps them current while
    /// it is the one asked.
    func ask(_ question: SettingsSearchIndex) {
        guard answer?.question != question else { return }
        let answer = Answer(question, entries: (try? core.query(question))?.entries ?? [])
        core.follow(question, owner: answer) { [weak core, weak answer] in
            guard let core, let answer else { return }
            answer.entries = (try? core.query(question))?.entries ?? []
        }
        self.answer = answer
    }

    // MARK: - Actions - Finding

    /// The sections `query` finds by their titles or their words, in page
    /// order, that the shell draws in `context`: none for an empty query.
    func sections(matching query: String, locale: Locale, in context: BrowserSettingsSearchContext)
        -> [SettingsSearchEntry]
    {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return (answer?.entries ?? []).filter { entry in
            context.shows(entry.target)
                && ([entry.title] + entry.terms).contains {
                    $0.range(of: query, options: [.caseInsensitive, .diacriticInsensitive], locale: locale) != nil
                }
        }
    }
}
