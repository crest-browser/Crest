import Foundation
import Observation

/// The shortcut settings keep keyboard focus and a search's place. The core
/// lists the rows, validates edits and answers with the next question.
@Observable
@MainActor
final class BrowserShortcutSettingsModel {
    // MARK: - Types

    private struct Search: Equatable {
        let text: String
        let filter: ShortcutFilter
        let keys: KeyCombination?
        let offered: [BrowserCommand]
    }

    // MARK: - Variables

    private let shortcuts: BrowserShortcutStore

    var searchText = "" {
        didSet { if searchText != oldValue { stopAsking() } }
    }
    var filter = ShortcutFilter.everything {
        didSet {
            guard filter != oldValue else { return }
            keySearch = nil
            stopAsking()
        }
    }

    private(set) var keySearch: BrowserShortcutKeySearch?
    private(set) var recording: ShortcutRecording?
    private(set) var question: ShortcutQuestion?
    private(set) var announcement: BrowserShortcutAnnouncement?

    /// Keep the matches while an edit changes the keys. The core reads them
    /// against the new bindings, so a row stays under the person's hand.
    @ObservationIgnored private var found:
        (
            search: Search, bindings: [ShortcutBinding], customized: Bool, list: ShortcutSettingsList
        )?

    var groups: [ShortcutSettingsGroup] { list?.groups ?? [] }
    var resetConfirmation: SettingsConfirmedCommit? { list?.resetAll }
    var searchedCaps: [KeyCap]? { list?.searchedCaps }

    private var list: ShortcutSettingsList? {
        let bindings = shortcuts.bindings
        let customized = shortcuts.hasCustomizations
        let search = Search(
            text: keySearch == nil ? searchText : "", filter: filter, keys: keySearch?.keys,
            offered: bindings.map(\.command))
        let kept = found.flatMap { $0.search == search ? $0 : nil }
        if let kept, kept.bindings == bindings, kept.customized == customized { return kept.list }
        let query = ReadShortcutSettings(
            text: search.text, filter: search.filter, keys: search.keys, keeping: kept?.list.matches)
        guard let result = shortcuts.settings(query) else { return nil }
        found = (search, bindings, customized, result)
        return result
    }

    // MARK: - Initializers

    init(shortcuts: BrowserShortcutStore) {
        self.shortcuts = shortcuts
    }

    // MARK: - Actions - Searching

    func disappear() {
        stopAsking()
        endKeySearch()
        found = nil
    }

    func toggleKeySearch() {
        stopAsking()
        guard keySearch == nil else {
            keySearch = nil
            return
        }
        filter = .everything
        keySearch = BrowserShortcutKeySearch()
    }

    func search(for shortcut: BrowserShortcut) {
        keySearch?.keys = shortcut.keys
        guard let list else { return }
        let titles = list.groups.flatMap(\.rows).map(\.title)
        let answer = titles.isEmpty ? [String(localized: SettingsLabel.noActionUsesKeys.text)] : titles
        announce([(list.searchedCaps ?? []).spokenDescription()] + answer)
    }

    func resumeKeySearch() {
        guard keySearch != nil else { return }
        stopAsking()
        keySearch?.isWaiting = true
    }

    func endKeySearch() {
        if keySearch?.keys == nil { keySearch = nil }
        keySearch?.isWaiting = false
    }

    // MARK: - Actions - Recording

    func toggleRecording(_ row: ShortcutSettingsRow) {
        if recording?.rowID == row.id { recording = nil } else if let next = row.recording { beginRecording(next) }
    }

    private func beginRecording(_ next: ShortcutRecording) {
        endKeySearch()
        question = nil
        recording = next
    }

    func endRecording(in id: String) {
        if recording?.rowID == id { recording = nil }
    }

    func record(_ shortcut: BrowserShortcut?) {
        guard let recording else { return }
        send(
            ShortcutEdit(
                subject: recording.subject, keys: shortcut?.keys, restoresDefault: false, confirmedRevision: nil))
    }

    func clearRecorded() {
        guard let recording else { return }
        self.recording = nil
        shortcuts.send(ClearRecordedShortcut(subject: recording.subject))
    }

    // MARK: - Actions - Changes

    func reset(_ row: ShortcutSettingsRow) {
        if let edit = row.reset { send(edit) }
    }

    func resetAll(_ confirmation: SettingsConfirmedCommit) {
        stopAsking()
        found = nil
        shortcuts.send(confirmation.intent)
    }

    private func send(_ edit: ShortcutEdit) {
        stopAsking()
        let changes = shortcuts.send(ApplyShortcutEdit(edit: edit))
        if let answer = changes.compactMap(\.shortcutQuestionAsked).first { ask(answer.question) }
    }

    // MARK: - Actions - Questions

    func answerQuestion() {
        guard let question else { return }
        if let edit = question.replacement { send(edit) } else { beginRecording(question.recording) }
    }

    func cancelQuestion() {
        question = nil
    }

    private func ask(_ question: ShortcutQuestion) {
        self.question = question
        announce([question.caps.spokenDescription(), question.message])
    }

    private func announce(_ parts: [String]) {
        announcement = BrowserShortcutAnnouncement(text: parts.filter { !$0.isEmpty }.joined(separator: ", "))
    }

    private func stopAsking() {
        recording = nil
        question = nil
    }

    // MARK: - Actions - Menu

    func menuRows(for row: ShortcutSettingsRow) -> [MenuRow] {
        guard let command = row.recording?.subject.command else { return [] }
        return shortcuts.menuRows(for: command)
    }

    func choose(_ choice: MenuChoice) {
        guard let answer = shortcuts.choose(choice) else { return }
        stopAsking()
        if let recording = answer.recording { beginRecording(recording) }
        if let question = answer.question { ask(question) }
    }
}

/// A fresh identity makes assistive technology repeat the same words.
struct BrowserShortcutAnnouncement: Identifiable, Equatable, Sendable {
    let id = UUID()
    let text: String
}

struct BrowserShortcutKeySearch: Equatable, Sendable {
    var isWaiting = true
    var keys: KeyCombination?
}
