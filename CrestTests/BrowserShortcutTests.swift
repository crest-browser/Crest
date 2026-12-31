import AppKit
import XCTest

@testable import Crest

final class BrowserShortcutTests: XCTestCase {
    @MainActor
    func testNativeDispatchUsesCurrentOverridesAndLeavesDisabledCommandsToTheResponder() throws {
        let store = BrowserShortcutStore()
        let event = try XCTUnwrap(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero,
                modifierFlags: [.command, .shift], timestamp: 0, windowNumber: 0, context: nil,
                characters: "i", charactersIgnoringModifiers: "i", isARepeat: false, keyCode: 34))
        XCTAssertEqual(store.command(for: event, isEnabled: { _ in true }), .toggleDeveloperToolbar)
        XCTAssertNil(store.command(for: event, isEnabled: { _ in false }))
        let model = BrowserShortcutSettingsModel(shortcuts: store)
        model.toggleRecording(try row(.toggleDeveloperToolbar, in: model))
        model.clearRecorded()
        XCTAssertNil(store.command(for: event, isEnabled: { _ in true }))
        model.toggleRecording(try row(.newTab, in: model))
        model.record(BrowserShortcut(key: .character("i"), modifiers: [.command, .shift]))
        XCTAssertNil(model.question)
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

        let model = BrowserShortcutSettingsModel(shortcuts: store)
        model.toggleRecording(try row(.showHistory, in: model))
        model.record(commandH)
        XCTAssertNotNil(model.question?.replacement)
        model.answerQuestion()
        XCTAssertNil(model.question)
        for menu in menus { menuBar.menuNeedsUpdate(menu) }
        XCTAssertEqual(BrowserShortcut(keyEquivalentOf: history), commandH)
        XCTAssertNil(BrowserShortcut(keyEquivalentOf: hide))

        model.reset(try row(.showHistory, in: model))
        for menu in menus { menuBar.menuNeedsUpdate(menu) }
        XCTAssertNotEqual(BrowserShortcut(keyEquivalentOf: history), commandH)
        XCTAssertEqual(BrowserShortcut(keyEquivalentOf: hide), commandH)
    }

    @MainActor
    private func row(_ command: BrowserCommand, in model: BrowserShortcutSettingsModel) throws -> ShortcutSettingsRow {
        try XCTUnwrap(model.groups.flatMap(\.rows).first { $0.recording?.subject.command == command })
    }
}
