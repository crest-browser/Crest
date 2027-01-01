import Observation

/// Holds one Settings answer and refreshes it after a relevant core batch lands.
@MainActor @Observable
final class BrowserSettingsPagePresenter {
    // MARK: - Variables

    private let core: CrestCore
    private let answer: CoreLiveAnswer<SettingsPageContentAnswer>
    var content: SettingsPageContentAnswer? { answer.content }
    var confirmation: BrowserSettingsConfirmation?

    // MARK: - Initializers

    init<Question: Query>(core: CrestCore, question: Question) where Question.Answer == SettingsPageContentAnswer {
        self.core = core
        answer = CoreLiveAnswer(core: core, question: question)
    }

    // MARK: - Actions - Committing

    func commit(_ commit: SettingsCommit) {
        commit.perform(on: self)
    }

    func send(_ intent: any Intent) {
        _ = try? core.send(intent)
    }
}

extension BrowserSettingsPagePresenter: SettingsCommitPerformer {
    func settingsConfirmedCommit(_ value: SettingsConfirmedCommit) {
        confirmation = BrowserSettingsConfirmation(change: value) { [weak self] in self?.send(value.intent) }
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
