import AppKit
import XCTest

@testable import Crest

final class BrowserShortcutTests: XCTestCase {
    @MainActor
    func testNativeDispatchUsesCurrentOverridesAndLeavesDisabledCommandsToTheResponder() throws {
        let core = CrestCore()
        let store = BrowserShortcutStore(core: core)
        let event = try XCTUnwrap(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero,
                modifierFlags: [.command, .shift], timestamp: 0, windowNumber: 0, context: nil,
                characters: "i", charactersIgnoringModifiers: "i", isARepeat: false, keyCode: 34))
        XCTAssertEqual(store.command(for: event, isEnabled: { _ in true }), .toggleDeveloperToolbar)
        XCTAssertNil(store.command(for: event, isEnabled: { _ in false }))
        let page = BrowserShortcutsPage(core: core, tab: nil)
        let toolbar = ShortcutSubject(command: .toggleDeveloperToolbar, allNumbers: false)
        XCTAssertNil(try choose(ClearRecordedShortcut(subject: toolbar), in: page))
        XCTAssertNil(store.command(for: event, isEnabled: { _ in true }))
        let edit = ShortcutEdit(
            subject: ShortcutSubject(command: .newTab, allNumbers: false),
            keys: try XCTUnwrap(BrowserShortcut(event: event)).keys, restoresDefault: false, confirmedRevision: nil)
        XCTAssertNil(try choose(ApplyShortcutEdit(edit: edit), in: page))
        XCTAssertEqual(store.command(for: event, isEnabled: { _ in true }), .newTab)
    }

    @MainActor
    func testHideCrestGivesCommandHToTheCommandAssignedIt() throws {
        let app = NSApplication.shared
        let (mainMenu, servicesMenu) = (app.mainMenu, app.servicesMenu)
        let (windowsMenu, helpMenu) = (app.windowsMenu, app.helpMenu)
        defer {
            app.mainMenu = mainMenu
            app.servicesMenu = servicesMenu
            app.windowsMenu = windowsMenu
            app.helpMenu = helpMenu
        }
        let core = CrestCore()
        let store = BrowserShortcutStore(core: core)
        let shell = BrowserMacShell(engineHost: WebKitShellHost())
        let menuBar = BrowserMacMenuBar(shell: shell, shortcuts: store, state: core.state)
        menuBar.install()
        let menus = try XCTUnwrap(app.mainMenu).items.compactMap(\.submenu)
        let items = menus.flatMap(\.items)
        let hide = try XCTUnwrap(items.first { $0.action == #selector(NSApplication.hide(_:)) })
        let history = try XCTUnwrap(items.first { $0.representedObject as? BrowserCommand == .showHistory })
        let commandH = BrowserShortcut(key: .character("h"), modifiers: .command)
        XCTAssertEqual(BrowserShortcut(keyEquivalentOf: hide), commandH)

        let page = BrowserShortcutsPage(core: core, tab: nil)
        let edit = ShortcutEdit(
            subject: ShortcutSubject(command: .showHistory, allNumbers: false),
            keys: commandH.keys, restoresDefault: false, confirmedRevision: nil)
        let question = try choose(ApplyShortcutEdit(edit: edit), in: page)
        let replace = ApplyShortcutEdit(edit: try XCTUnwrap(question?.replacement))
        let otherPage = BrowserShortcutsPage(core: core, tab: nil)
        XCTAssertThrowsError(try choose(replace, in: otherPage))
        XCTAssertNil(try choose(replace, in: page))
        for menu in menus { menuBar.menuNeedsUpdate(menu) }
        XCTAssertEqual(BrowserShortcut(keyEquivalentOf: history), commandH)
        XCTAssertNil(BrowserShortcut(keyEquivalentOf: hide))

        let reset = ShortcutEdit(subject: edit.subject, keys: nil, restoresDefault: true, confirmedRevision: nil)
        XCTAssertNil(try choose(ApplyShortcutEdit(edit: reset), in: page))
        for menu in menus { menuBar.menuNeedsUpdate(menu) }
        XCTAssertNotEqual(BrowserShortcut(keyEquivalentOf: history), commandH)
        XCTAssertEqual(BrowserShortcut(keyEquivalentOf: hide), commandH)
    }

    @MainActor
    private func choose(_ intent: some Intent, in page: BrowserShortcutsPage) throws -> ShortcutQuestion? {
        var writer = WireWriter()
        intent.encodeIntent(into: &writer)
        let data = try page.choose(Data(writer.bytes))
        guard !data.isEmpty else { return nil }
        var reader = WireReader(Array(data))
        let answer = try ShortcutQuestionAsked(from: &reader)
        try reader.finish()
        return answer.question
    }
}
