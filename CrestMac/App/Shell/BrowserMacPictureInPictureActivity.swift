import AppKit

/// Routes AppKit departures to the browser window the person was using.
@MainActor
final class BrowserMacPictureInPictureActivity: NSObject {
    // MARK: - Variables

    private let pagesForWindow: (NSWindow) -> BrowserPagePool?
    private let spaceAccess: BrowserSpaceAccessController
    private weak var focusedWindow: NSWindow?
    /// The window Crest was showing when it stopped being the active app,
    /// kept until another app takes over or Crest becomes active again.
    private weak var departedWindow: NSWindow?

    // MARK: - Initializers

    init(spaceAccess: BrowserSpaceAccessController, pagesForWindow: @escaping (NSWindow) -> BrowserPagePool?) {
        self.spaceAccess = spaceAccess
        self.pagesForWindow = pagesForWindow
        super.init()
        let center = NotificationCenter.default
        center.addObserver(
            self, selector: #selector(windowDidBecomeKey(_:)), name: NSWindow.didBecomeKeyNotification, object: nil)
        center.addObserver(
            self, selector: #selector(appWillResignActive), name: NSApplication.willResignActiveNotification,
            object: nil)
        center.addObserver(
            self, selector: #selector(appDidResignActive), name: NSApplication.didResignActiveNotification, object: nil)
        center.addObserver(
            self, selector: #selector(appDidBecomeActive), name: NSApplication.didBecomeActiveNotification, object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(
            self, selector: #selector(desktopDidChange), name: NSWorkspace.activeSpaceDidChangeNotification,
            object: NSWorkspace.shared)
        workspace.addObserver(
            self, selector: #selector(otherAppDidActivate(_:)), name: NSWorkspace.didActivateApplicationNotification,
            object: NSWorkspace.shared)
    }

    // MARK: - Actions - Departures

    @objc private func windowDidBecomeKey(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, pagesForWindow(window) != nil else { return }
        // A window on the destination desktop can become key before the
        // workspace sends its desktop change. Consider the old window first.
        if window !== focusedWindow {
            checkDesktopDeparture()
            focusedWindow = window
        }
        returnToSource(in: window)
    }

    @objc private func appWillResignActive() {
        departedWindow = NSApp.keyWindow ?? focusedWindow
        // The app taking over can announce itself before Crest resigns.
        if let frontmost = NSWorkspace.shared.frontmostApplication { switchApps(to: frontmost) }
    }

    @objc private func otherAppDidActivate(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        else { return }
        switchApps(to: app)
    }

    /// Only an app with its own windows and menu bar counts as a switch.
    /// Crest's window stays in view while a system agent takes the keyboard:
    /// Universal Control does when the pointer works another Mac, and so do
    /// Spotlight, Notification Center and menu bar extras.
    private func switchApps(to app: NSRunningApplication) {
        guard app.activationPolicy == .regular,
            app.processIdentifier != NSRunningApplication.current.processIdentifier,
            let window = departedWindow
        else { return }
        departedWindow = nil
        request(from: window, for: .appSwitch) { $0.isOnActiveSpace && !NSApp.isActive }
    }

    @objc private func appDidResignActive() {
        BrowserPictureInPicturePresenter.refreshVideoSurface()
    }

    @objc private func desktopDidChange() {
        BrowserPictureInPicturePresenter.refreshVideoSurface()
        checkDesktopDeparture()
        if NSApp.isActive, let window = NSApp.keyWindow, window.isOnActiveSpace, pagesForWindow(window) != nil {
            focusedWindow = window
            returnToSource(in: window)
        }
    }

    @objc private func appDidBecomeActive() {
        departedWindow = nil
        BrowserPictureInPicturePresenter.refreshVideoSurface()
        if let window = NSApp.keyWindow ?? focusedWindow { returnToSource(in: window) }
    }

    private func returnToSource(in window: NSWindow) {
        guard NSApp.isActive, window.isKeyWindow, window.isOnActiveSpace,
            let pages = pagesForWindow(window), pages.presentationWindow === window
        else { return }
        pages.returnPictureInPictureToVisibleSources()
    }

    private func checkDesktopDeparture() {
        guard let window = focusedWindow, !window.isOnActiveSpace else { return }
        focusedWindow = nil
        request(from: window, for: .desktopSwitch) { !$0.isOnActiveSpace }
    }

    private func request(
        from window: NSWindow,
        for trigger: BrowserAutomaticPictureInPictureCoordinator.Trigger,
        while away: @escaping @MainActor (NSWindow) -> Bool
    ) {
        guard let pages = pagesForWindow(window), let tabID = pages.activeTabID else { return }
        // Let the app finish deactivating and the Space lock reach the core
        // before a player can put a surface in front of another app.
        DispatchQueue.main.async { [weak self, weak pages, weak window] in
            guard let self, let pages, let window, pages.presentationWindow === window,
                !window.isMiniaturized, pages.activeTabID == tabID, away(window)
            else { return }
            pages.requestAutomaticPictureInPicture(for: trigger, access: spaceAccess)
        }
    }
}
