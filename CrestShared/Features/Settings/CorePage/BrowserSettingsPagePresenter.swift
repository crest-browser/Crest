import Observation

/// Holds one Settings answer and refreshes it after a relevant core batch lands.
@MainActor @Observable
final class BrowserSettingsPagePresenter {
    // MARK: - Types

    @MainActor @Observable
    fileprivate final class Answer {
        // MARK: - Variables

        var content: SettingsPageContentAnswer?

        // MARK: - Initializers

        init(_ content: SettingsPageContentAnswer?) {
            self.content = content
        }
    }

    // MARK: - Variables

    private let core: CrestCore
    private let startReading: @MainActor () -> Answer

    /// Read on first draw, once the view has installed this presenter in its state.
    @ObservationIgnored private lazy var answer = startReading()
    var content: SettingsPageContentAnswer? { answer.content }
    var confirmation: SettingsConfirmedCommit?

    // MARK: - Initializers

    init<Question: Query>(core: CrestCore, question: Question) where Question.Answer == SettingsPageContentAnswer {
        self.core = core
        startReading = { [core] in
            let answer = Answer(try? core.query(question))
            core.follow(question, owner: answer) { [weak core, weak answer] in
                guard let core, let answer else { return }
                let next = try? core.query(question)
                if answer.content != next {
                    answer.content = next
                }
            }
            return answer
        }
    }

    // MARK: - Actions - Committing

    func commit(_ commit: SettingsCommit) {
        commit.perform(on: self)
    }

    func send(_ intent: any Intent) {
        #if os(macOS)
            let before = BrowserAppPreferenceStore.shared.checksSpelling
        #endif
        _ = try? core.send(intent)
        #if os(macOS)
            let preferences = BrowserAppPreferenceStore.shared
            if before != preferences.checksSpelling {
                preferences.recordWebKitSpellChecking()
            }
        #endif
    }

    func confirm(_ confirmed: SettingsConfirmedCommit) {
        confirmation = nil
        send(confirmed.intent)
    }
}

extension BrowserSettingsPagePresenter: SettingsCommitPerformer {
    func settingsConfirmedCommit(_ value: SettingsConfirmedCommit) {
        confirmation = value
    }

    func settingsImmediateCommit(_ value: SettingsImmediateCommit) {
        send(value.intent)
    }

    func settingsSequenceCommit(_ value: SettingsSequenceCommit) {
        for commit in value.commits {
            commit.perform(on: self)
        }
    }
}
