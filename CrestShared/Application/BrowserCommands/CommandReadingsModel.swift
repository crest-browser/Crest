import Foundation
import Observation

/// What each command would do now in one window, which everything that shows a
/// command draws. The core reads them all in one answer, asked when what the
/// window says of itself or a change the question names moves one, never as a
/// view draws. A command's reading is observed on its own, so a button draws
/// again only when its own command changes.
@MainActor
final class CommandReadingsModel {
    // MARK: - Types

    /// The reading of one command, held apart from the others.
    @MainActor
    @Observable
    fileprivate final class Entry: BrowserStoreFirstObservable {
        var reading: CommandReading? { observed(\.storedReading, as: \.reading) }

        @ObservationIgnored private var storedReading: CommandReading?

        init(_ reading: CommandReading?) {
            storedReading = reading
        }

        func take(_ reading: CommandReading?) {
            publish(reading, into: \.storedReading, as: \.reading)
        }
    }

    // MARK: - Variables

    private let core: CrestCore
    /// Where the window's commands act, read from what the window observes.
    private let context: @MainActor () -> CommandContext
    private var question: CommandReadings
    private var readings: [BrowserCommand: CommandReading] = [:]
    /// Only the commands a view actually reads need an observation registrar.
    private var entries: [BrowserCommand: Entry] = [:]

    // MARK: - Initializers

    /// Reads the commands where `context` says, and again whenever something
    /// it read changes.
    init(core: CrestCore, context: @escaping @MainActor () -> CommandContext) {
        self.core = core
        self.context = context
        question = CommandReadings(context: context(), only: nil)
        ask()
        core.follow(question, owner: self) { [weak self] in self?.ask() }
        followContext()
    }

    // MARK: - Actions - Reading

    /// What `command` would do now, or nil where this device does not offer it.
    func reading(of command: BrowserCommand) -> CommandReading? {
        entry(for: command).reading
    }

    private func entry(for command: BrowserCommand) -> Entry {
        if let existing = entries[command] { return existing }
        let entry = Entry(readings[command])
        entries[command] = entry
        return entry
    }

    // MARK: - Actions - Asking

    /// Asks again when the context reads differently, once for however many
    /// changes one turn made to it.
    private func followContext() {
        let next = withObservationTracking {
            CommandReadings(context: context(), only: nil)
        } onChange: { [weak self] in
            Task { @MainActor in self?.followContext() }
        }
        guard next != question else { return }
        question = next
        ask()
    }

    /// Takes the core's answer. One it can't give keeps the last.
    private func ask() {
        guard let answer = try? core.query(question) else { return }
        readings.removeAll(keepingCapacity: true)
        readings.reserveCapacity(answer.count)
        for reading in answer { readings[reading.call.command] = reading }
        for (command, entry) in entries { entry.take(readings[command]) }
    }
}
