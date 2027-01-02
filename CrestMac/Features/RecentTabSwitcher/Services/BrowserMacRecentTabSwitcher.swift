import AppKit
import SwiftUI

/// The recent tabs while a Most Recent Tab shortcut is held. The core keeps
/// the hold: which tab is highlighted, when the panel shows and what each key
/// does. This tells it the keys and releases AppKit hears, and shows the panel
/// over the window while the core says so. It also starts each window's small
/// pictures of its tabs once the window is in use.
@MainActor
final class BrowserMacRecentTabSwitcher {
    // MARK: - Types

    /// A hold in progress.
    private struct Hold {
        let model: RecentTabSwitcherModel
        let window: NSWindow
        let chrome: BrowserChromeState
        let actions: BrowserCommandActions
        /// What the window showed when the core last said something of the hold.
        var shown: WindowState
    }

    // MARK: - Variables

    private weak var shell: BrowserMacShell?
    private var hold: Hold?
    private var monitors: [Any] = []
    private var observers: [NSObjectProtocol] = []

    // MARK: - Actions - Monitoring

    /// Watches modifier releases and clicks, and what takes Crest out of use.
    func start(in shell: BrowserMacShell) {
        guard monitors.isEmpty else { return }
        self.shell = shell
        monitors = [
            NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
                self?.modifiersChanged(to: ShortcutModifiers(event.modifierFlags))
                return event
            } as Any,
            NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) {
                [weak self] event in
                self?.mouseDown(event) == true ? nil : event
            } as Any,
        ]
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) {
                [weak self] note in
                let window = (note.object as AnyObject?).map(ObjectIdentifier.init)
                MainActor.assumeIsolated {
                    guard let self, let hold = self.hold, window == ObjectIdentifier(hold.window) else { return }
                    // The question of a page asked to close takes the key
                    // window until it is answered, and the hold stays.
                    guard !hold.model.held.isClosing || hold.window.attachedSheet == nil else { return }
                    self.release()
                }
            },
            center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) {
                [weak self] _ in MainActor.assumeIsolated { self?.release() }
            },
            center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) {
                [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if let hold = self.hold, let keyWindow = NSApp.keyWindow,
                        keyWindow !== hold.window, keyWindow.sheetParent !== hold.window
                    {
                        self.release()
                    }
                    self.followKeyWindow()
                }
            },
        ]
        shell.application?.browser.core.follow(HeldRecentTabsChanged.self, owner: self) { [weak self] change in
            guard let self, change.windowID == self.hold?.model.browser.windowID else { return }
            self.follow(change.held)
        }
        followKeyWindow()
    }

    // MARK: - Actions - Holding

    /// Begins a hold for `command`'s keys in the key window, and answers
    /// whether the core holds its tabs now. The command jumps at once
    /// otherwise.
    func begin(_ command: BrowserCommand) -> Bool {
        guard hold == nil, let windows = shell?.windows, let context = windows.activeContext,
            let window = NSApp.keyWindow
        else { return false }
        let browser = context.browser
        let isRightToLeft = window.contentView?.userInterfaceLayoutDirection == .rightToLeft
        let changes = try? browser.core.send(
            HoldRecentTabs(
                windowID: browser.windowID, command: command,
                layoutDirection: isRightToLeft ? .rightToLeft : .leftToRight))
        guard let held = changes?.compactMap(\.heldRecentTabsChanged).last?.held else { return false }
        hold = Hold(
            model: RecentTabSwitcherModel(held: held, browser: browser, snapshots: pictures(for: context)),
            window: window, chrome: context.chrome, actions: windows.keyActions, shown: browser.window)
        return true
    }

    /// Takes a key down while a hold is on, and answers whether the switcher
    /// took it from the page: every key while the panel is up, and before it
    /// only one that did something.
    func handleKeyDown(_ event: NSEvent) -> Bool {
        guard let hold, NSApp.modalWindow == nil, hold.window.attachedSheet == nil else { return false }
        let before = hold.model.held
        guard let keys = BrowserShortcut(event: event)?.keys else { return before.isShown }
        send(PressHeldRecentTabsKey(windowID: hold.model.browser.windowID, keys: keys, isRepeat: event.isARepeat))
        guard keys.modifiers.isSuperset(of: before.modifiers) else { return false }
        return before.isShown || self.hold?.model.held != before
    }

    private func modifiersChanged(to down: ShortcutModifiers) {
        guard let hold else { return }
        send(ChangeHeldRecentTabsModifiers(windowID: hold.model.browser.windowID, down: down))
    }

    /// Clicks outside the open panel close it and go no further.
    private func mouseDown(_ event: NSEvent) -> Bool {
        guard let hold, NSApp.modalWindow == nil, hold.window.attachedSheet == nil else { return false }
        let isShown = hold.model.held.isShown
        if isShown, event.window === hold.window, let content = hold.window.contentView {
            var point = content.convert(event.locationInWindow, from: nil)
            if !content.isFlipped { point.y = content.bounds.height - point.y }
            if hold.model.panelFrame.contains(point) { return false }
        }
        release()
        return isShown
    }

    /// Lets go of the held tabs without switching.
    private func release() {
        guard let hold else { return }
        send(ReleaseHeldRecentTabs(windowID: hold.model.browser.windowID))
    }

    private func send(_ intent: some Intent) {
        _ = try? hold?.model.browser.core.send(intent)
    }

    // MARK: - Actions - Following

    /// Shows what the core says of the hold, or that it is over when `held` is
    /// nil, and the tab the window shows by then.
    private func follow(_ held: HeldRecentTabs?) {
        guard var current = hold else { return }
        let browser = current.model.browser
        let before = current.model.held
        let moved = browser.window != current.shown
        let origin = current.shown.shownSpaceID
        current.shown = browser.window
        if let held { current.model.held = held }
        hold = held == nil ? nil : current
        current.chrome.recentTabs = held?.isShown == true ? current.model : nil
        if moved {
            browser.showsAnew()
            // An item can stand in another Space of the shown one's group.
            if browser.selectedSpaceID != origin {
                browser.willLeaveSpace?()
                browser.followSpaceMove(from: origin, direction: nil)
            }
            current.actions.pages.select()
        }
        guard let held, held.isShown else { return }
        if !before.isShown {
            if let item = held.items.first { current.model.snapshots.capture(item.tabIDs, refreshing: true) }
            // A release Crest never heard ends the hold as the panel appears.
            let down = ShortcutModifiers(NSEvent.modifierFlags)
            guard down.isSuperset(of: held.modifiers) else { return modifiersChanged(to: down) }
        }
        guard !before.isShown || before.highlighted != held.highlighted || before.items != held.items else { return }
        announce(current.model.spokenTitle(at: held.highlighted), in: current.window)
    }

    private func announce(_ text: String, in window: NSWindow) {
        guard !text.isEmpty else { return }
        NSAccessibility.post(
            element: window, notification: .announcementRequested,
            userInfo: [
                .announcement: text,
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ])
    }

    // MARK: - Actions - Pictures

    /// Starts keeping pictures for the key window, once it is a browser window.
    private func followKeyWindow() {
        guard let context = shell?.windows?.activeContext else { return }
        _ = pictures(for: context)
    }

    /// The window's pictures, which follow what it shows from the first time
    /// it is asked for them.
    private func pictures(for context: BrowserMacWindowContext) -> BrowserTabPictures {
        let access = shell?.application?.spaceAccess
        let pictures = context.pages.tabPictures
        pictures.follow { access?.isLocked($0) ?? true }
        return pictures
    }
}
