import Observation

/// Starts reading on first use, after SwiftUI installs the owner in view state.
@MainActor
final class CoreLiveAnswer<Value: Sendable> {
    // MARK: - Types

    @MainActor @Observable
    fileprivate final class Answer {
        var content: Value?
    }

    // MARK: - Variables

    private let read: () -> Answer
    private lazy var held = read()
    var content: Value? { held.content }

    // MARK: - Initializers

    init<Question: Query>(core: CrestCore, question: Question) where Question.Answer == Value {
        read = {
            let answer = Answer()
            answer.content = try? core.query(question)
            core.follow(question, owner: answer) { [weak core, weak answer] in
                guard let core, let answer else { return }
                answer.content = try? core.query(question)
            }
            return answer
        }
    }
}
