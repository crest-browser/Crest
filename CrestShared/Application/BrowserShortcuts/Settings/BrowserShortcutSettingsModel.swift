import Foundation
import Observation

@Observable
@MainActor
final class BrowserShortcutSettingsModel {
    private let shortcuts: BrowserShortcutStore

    var searchText = ""
    var validationIssue: BrowserShortcutValidationIssue?
    var pendingConflict: BrowserShortcutPendingConflict?

    @ObservationIgnored private var searchProvider: any BrowserShortcutSearchProviding
    @ObservationIgnored private var cachedGroupsQuery: String?
    @ObservationIgnored private var cachedGroupsShortcuts: [BrowserShortcut?] = []
    @ObservationIgnored private var cachedGroupsRevision = 0
    @ObservationIgnored private var cachedGroupsCachedRevision = -1
    @ObservationIgnored private var cachedGroups: [BrowserShortcutCommandGroup]?

    init(
        shortcuts: BrowserShortcutStore,
        searchProvider: any BrowserShortcutSearchProviding
    ) {
        self.shortcuts = shortcuts
        self.searchProvider = searchProvider
    }

    var isPresentingConflict: Bool {
        get { pendingConflict != nil }
        set {
            if !newValue {
                pendingConflict = nil
            }
        }
    }

    var hasCrestCustomizations: Bool {
        shortcuts.hasCustomizations
    }

    func shortcut(
        for command: BrowserCommand
    ) -> BrowserShortcut? {
        shortcuts.shortcut(for: command)
    }

    func isCustomized(_ command: BrowserCommand) -> Bool {
        shortcuts.isCustomized(command)
    }

    func preference(for command: BrowserCommand) -> ShortcutPreference {
        shortcuts.preference(for: command)
    }

    func choosesPreference(_ command: BrowserCommand) -> Bool {
        shortcuts.choosesPreference(command)
    }

    func choose(_ preference: ShortcutPreference, for command: BrowserCommand) {
        shortcuts.choose(preference, for: command)
    }

    var commandGroups: [BrowserShortcutCommandGroup] {
        // Observe searchText and shortcut store changes so SwiftUI invalidates
        // when filtering or bindings change, while caching the grouped array
        // across scroll-time reads.
        let query = searchText
        let offered = shortcuts.offeredCommands
        let currentShortcuts = offered.map { shortcuts.shortcut(for: $0) }
        if let cachedGroups, cachedGroupsQuery == query,
            cachedGroupsCachedRevision == cachedGroupsRevision,
            cachedGroupsShortcuts == currentShortcuts
        {
            return cachedGroups
        }
        let matches: [BrowserCommand]
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            matches = offered
        } else {
            matches = zip(offered, currentShortcuts).compactMap { command, shortcut in
                searchProvider.matches(
                    command,
                    currentShortcut: shortcut,
                    query: query
                ) ? command : nil
            }
        }
        var bySection: [CommandSection: [BrowserCommand]] = [:]
        for command in matches {
            bySection[command.section, default: []].append(command)
        }
        let groups = CommandSection.all.compactMap { section -> BrowserShortcutCommandGroup? in
            guard let commands = bySection[section], !commands.isEmpty else { return nil }
            return BrowserShortcutCommandGroup(section: section, commands: commands)
        }
        cachedGroupsQuery = query
        cachedGroupsShortcuts = currentShortcuts
        cachedGroupsCachedRevision = cachedGroupsRevision
        cachedGroups = groups
        return groups
    }

    func updateSearchProvider(
        _ searchProvider: any BrowserShortcutSearchProviding
    ) {
        self.searchProvider = searchProvider
        cachedGroupsRevision &+= 1
        cachedGroups = nil
    }

    func record(
        _ shortcut: BrowserShortcut?,
        for command: BrowserCommand
    ) {
        guard let shortcut else {
            shortcuts.clearShortcut(for: command)
            validationIssue = nil
            return
        }

        shortcuts.assign(shortcut, to: command).apply(to: self, recording: shortcut, for: command)
    }

    func replacePendingConflict() {
        guard let pendingConflict else { return }
        if pendingConflict.resetsCommand {
            shortcuts.reclaim(pendingConflict.command)
        } else {
            _ = shortcuts.reassign(
                pendingConflict.shortcut,
                to: pendingConflict.command
            )
        }
        self.pendingConflict = nil
        validationIssue = nil
    }

    func cancelPendingConflict() {
        pendingConflict = nil
    }

    func reset(_ command: BrowserCommand) {
        let result = shortcuts.reset(command)
        validationIssue = nil
        guard let shortcut = command.defaultShortcut else { return }
        result.apply(to: self, recording: shortcut, for: command)
        pendingConflict?.resetsCommand = true
    }

    func resetAllCrestShortcuts() {
        shortcuts.resetAll()
        validationIssue = nil
    }

    func reportInvalidShortcut() {
        validationIssue = .invalidShortcut
    }

}
