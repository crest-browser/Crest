import AppKit

/// The bundled editor asks the same core questions as every desktop. Only
/// AppKit captures its keys and shows the menu beside the chosen row.
@MainActor
final class BrowserShortcutsPage {
    // MARK: - Variables

    private let core: CrestCore
    private weak var tab: BrowserSettingsTabState?
    private let initial: ReadShortcutSettings
    private var revision = 0
    private var pending: ShortcutEdit?
    private var catcher: BrowserShortcutKeyCatcherView?
    private weak var menu: NSMenu?
    private var retired = false

    // MARK: - Initializers

    init(core: CrestCore, tab: BrowserSettingsTabState?) {
        self.core = core
        self.tab = tab
        initial = tab?.shortcutSearch ?? ReadShortcutSettings(text: "", filter: .everything, keys: nil, keeping: nil)
    }

    // MARK: - Actions - Reading

    func follow(owner: AnyObject, refresh: @escaping @MainActor () -> Void) {
        core.follow(initial, owner: owner) { [weak self] in
            self?.revision += 1
            refresh()
        }
    }

    /// The editor reuses its search while the offered commands stay the same.
    func encode(into writer: inout WireWriter) throws {
        ShortcutsPageSnapshot(
            initial: initial, revision: revision, isCustomized: core.state.shortcutsAreCustomized,
            offered: core.state.shortcutBindings.map(\.command)
        ).encode(into: &writer)
        if revision == 0 { writer.append(try core.encodedAnswer(initial)) }
    }

    func query(_ data: Data) throws -> Data {
        let question = try WireReader.payload(data, ReadShortcutSettings.init(from:))
        tab?.shortcutSearch = ReadShortcutSettings(
            text: question.text, filter: question.filter, keys: question.keys, keeping: nil)
        return Data(try core.encodedAnswer(question))
    }

    // MARK: - Actions - Editing

    /// The renderer can answer only a conflict returned to this editor.
    /// The core also checks whether the binding changed since it asked.
    func choose(_ data: Data) throws -> Data {
        let intent = try WireReader.payload(data, CoreCodec.decodeIntent(from:))
        if let clear = intent as? ClearRecordedShortcut {
            pending = nil
            try core.send(clear)
            return Data()
        }
        guard let apply = intent as? ApplyShortcutEdit,
            apply.edit.confirmedRevision == nil || apply.edit == pending
        else { throw WireError.malformed("Unavailable shortcut edit") }
        pending = nil
        return try core.encodedReply(to: apply) { change in
            guard let asked = change.shortcutQuestionAsked else { return false }
            self.pending = asked.question.replacement
            return true
        }
    }

    // MARK: - Actions - Native controls

    func respond(
        to message: BrowserInternalPage.Message, data: Data, in view: NSView,
        reply: @escaping @MainActor (Data) -> Void
    ) throws {
        if message == .nextKey {
            guard let catcher, data.isEmpty else { return reply(Data()) }
            return catcher.nextKey(reply)
        }
        catcher?.stop()
        catcher = nil
        if message == .menu {
            reply(try openMenu(data, in: view))
        } else if data.isEmpty {
            reply(Data())
        } else {
            pending = nil
            catcher = try BrowserShortcutKeyCatcherView(in: view, request: data, reply: reply)
        }
    }

    func retire() {
        retired = true
        catcher?.stop()
        menu?.cancelTracking()
    }

    private func openMenu(_ data: Data, in view: NSView) throws -> Data {
        let request = try WireReader.payload(data, ShortcutMenuRequest.init(from:))
        let point = NSPoint(x: request.x, y: view.isFlipped ? request.y : view.bounds.height - request.y)
        guard view.bounds.contains(point), view.window?.isKeyWindow == true else { return Data() }
        let rows = try core.query(request.menu).rows
        guard !rows.isEmpty else { return Data() }
        var selected: MenuChoice?
        let menu = CoreAppKitMenu(rows: rows) { selected = $0 }.make()
        self.menu = menu
        menu.popUp(positioning: nil, at: point, in: view)
        guard let selected, !retired, view.window?.isKeyWindow == true else { return Data() }
        let context = CommandContext(windowID: nil, layoutDirection: .leftToRight, fromKeys: false)
        let action = ChooseMenuEntry(choice: selected, context: context, surface: nil)
        return try core.encodedReply(to: action) { change in
            guard let answer = change.menuReplied, answer.windowID == nil,
                case .shortcutRowAnswered(let row) = answer.reply
            else { return false }
            self.pending = row.question?.replacement
            return true
        }
    }
}
