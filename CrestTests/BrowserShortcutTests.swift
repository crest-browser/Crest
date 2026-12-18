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
        store.clearShortcut(for: .toggleDeveloperToolbar)
        XCTAssertNil(store.command(for: event, isEnabled: { _ in true }))
        XCTAssertTrue(
            store.assign(BrowserShortcut(key: .character("i"), modifiers: [.command, .shift]), to: .newTab)
                is BrowserShortcutAssigned)
        XCTAssertEqual(store.command(for: event, isEnabled: { _ in true }), .newTab)
    }

    @MainActor
    func testMenuRefreshReservesCommandHForItsLiveBinding() throws {
        let app = NSApplication.shared
        let mainMenu = app.mainMenu
        let servicesMenu = app.servicesMenu
        let windowsMenu = app.windowsMenu
        let helpMenu = app.helpMenu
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
        let hideAction = #selector(NSApplication.hide(_:))
        let hide = try XCTUnwrap(menus.first?.items.first { $0.action == hideAction })
        let hideOthers = try XCTUnwrap(
            menus.first?.items.first { $0.action == #selector(NSApplication.hideOtherApplications(_:)) })
        let history = try XCTUnwrap(
            menus.flatMap(\.items).first { ($0.representedObject as? ShortcutCommand) == .showHistory })
        let commandH = BrowserShortcut(key: .character("h"), modifiers: .command)
        let commandY = BrowserShortcut(key: .character("y"), modifiers: .command)
        XCTAssertEqual(BrowserShortcut(keyEquivalentOf: hide), commandH)
        XCTAssertEqual(BrowserShortcut(keyEquivalentOf: history), commandY)

        XCTAssertTrue(store.assign(commandH, to: .showHistory) is BrowserShortcutAssigned)
        for menu in menus { menuBar.menuNeedsUpdate(menu) }
        XCTAssertEqual(BrowserShortcut(keyEquivalentOf: history), commandH)
        XCTAssertNil(BrowserShortcut(keyEquivalentOf: hide))
        XCTAssertEqual(hide.action, hideAction)
        XCTAssertTrue(hide.target === app)
        XCTAssertEqual(
            BrowserShortcut(keyEquivalentOf: hideOthers),
            BrowserShortcut(key: .character("h"), modifiers: [.command, .option]))

        store.reset(.showHistory)
        for menu in menus { menuBar.menuNeedsUpdate(menu) }
        XCTAssertEqual(BrowserShortcut(keyEquivalentOf: history), commandY)
        XCTAssertEqual(BrowserShortcut(keyEquivalentOf: hide), commandH)
    }

    private func special(
        _ key: ShortcutSpecialKey,
        _ modifiers: ShortcutModifiers
    ) -> BrowserShortcut {
        BrowserShortcut(key: .special(key), modifiers: modifiers)
    }
}
