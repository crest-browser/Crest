import Combine

/// Holds one Settings answer and refreshes it after a relevant core batch lands.
@MainActor
final class BrowserSettingsPagePresenter: ObservableObject {
    // MARK: - Variables

    private let core: CrestCore
    private let read: @MainActor () -> SettingsPageContentAnswer?
    @Published private(set) var content: SettingsPageContentAnswer?
    @Published var confirmation: SettingsConfirmedCommit?

    // MARK: - Initializers

    init<Question: Query>(core: CrestCore, question: Question) where Question.Answer == SettingsPageContentAnswer {
        self.core = core
        read = { try? core.query(question) }
        content = read()
        core.follow(question, owner: self) { [weak self] in
            guard let self else { return }
            self.content = self.read()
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
