import AppKit

/// Holds a quit until the core agrees to it and the edits the app accepted
/// are saved and staged for sync, then lets the entry point that asked finish
/// it: the engine that owns the process quits itself, and AppKit replies to
/// its own termination request. Nothing else ends the process before the
/// core's storage worker wrote the newest revision or its stager staged it.
/// A quit the person asks for from the keyboard or the Quit menu item can ask
/// them first.
@MainActor
final class BrowserMacQuit {
    // MARK: - Variables

    private unowned let application: BrowserMacApplication
    private unowned let windows: BrowserMacWindows
    /// A quit is being prepared or finished, so nothing new opens.
    private(set) var isQuitting = false
    /// The quit was allowed and handed to its entry point to finish.
    private var hasFinished = false
    /// The sheet asking whether to quit, while it shows.
    private var confirmation: NSAlert?

    // MARK: - Initializers

    init(application: BrowserMacApplication, windows: BrowserMacWindows) {
        self.application = application
        self.windows = windows
        application.browser.core.follow(QuitConfirmationAsked.self, owner: self) { [weak self] question in
            self?.ask(question)
        }
    }

    // MARK: - Actions - Quitting

    /// Quits for the person, who asked from the keyboard or the Quit menu
    /// item: when they chose to be asked, a sheet over the window in front
    /// asks first, and Don't Ask Again with Quit stops it asking. The app's
    /// own termination then runs `request` as any quit does; the system's
    /// quits, such as logging out or an update, never ask. A quit finished
    /// already goes back to the engine that owns the process with nothing more
    /// to ask.
    func confirmPersonsQuit() {
        guard !hasFinished else {
            NSApp.terminate(nil)
            return
        }
        guard !isQuitting, confirmation == nil else { return }
        let browser = application.browser
        browser.core.prepareToClose(ConfirmQuit(requestID: UUID(), workspaceID: browser.family.workspaceID)) {
            [weak self] allowed in
            self?.dismissConfirmation()
            if allowed { NSApp.terminate(nil) }
        }
    }

    private func ask(_ question: QuitConfirmationAsked) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Quit Crest?")
        alert.addButton(withTitle: String(localized: "Quit"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = String(localized: "Don’t ask again")
        confirmation = alert
        let answer: @MainActor (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard let self, self.confirmation === alert else { return }
            self.confirmation = nil
            let core = self.application.browser.core
            do {
                try core.send(
                    AnswerQuitConfirmation(
                        promptID: question.promptID, quits: response == .alertFirstButtonReturn,
                        stopsAsking: alert.suppressionButton?.state == .on))
            } catch {
                _ = try? core.send(CancelQuitPreparation(requestID: question.requestID))
            }
        }
        guard let window = NSApp.keyWindow ?? NSApp.mainWindow else {
            answer(alert.runModal())
            return
        }
        alert.beginSheetModal(for: window) { response in
            MainActor.assumeIsolated { answer(response) }
        }
    }

    /// A system quit can supersede a sheet that still waits for the person.
    private func dismissConfirmation() {
        guard let alert = confirmation else { return }
        confirmation = nil
        if let parent = alert.window.sheetParent {
            parent.endSheet(alert.window)
        } else if NSApp.modalWindow === alert.window {
            NSApp.abortModal()
        }
    }

    /// Asks to quit, which `finish` completes with whether it may: on a later
    /// turn of the main actor, once the core asked every page and the person
    /// about downloads in progress. Once allowed, the core keeps the windows
    /// open now for the next launch, the Quick Windows close and every edit is
    /// flushed before `finish` runs. Answers false when the shell has nothing
    /// to hold, having finished already, so the entry point quits at once.
    ///
    /// A quit the core defers while a Space is deleted is asked for again once
    /// the deletion moves on, through the application's own `terminate`, which
    /// reaches this again from the entry point.
    func request(finish: @escaping @MainActor (_ allowed: Bool) -> Void) -> Bool {
        guard !hasFinished else { return false }
        guard !isQuitting else { return true }
        isQuitting = true
        application.quitPreparation.prepare(
            retry: { NSApp.terminate(nil) },
            completion: { [weak self] allowed in
                guard let self else { return }
                guard allowed else {
                    isQuitting = false
                    // An update relaunch that asked for this quit is offered again.
                    application.softwareUpdates.model.applicationStayedOpen()
                    finish(false)
                    return
                }
                // The core keeps the windows open now for the next launch
                // before any of them closes as the app goes.
                self.windows.rememberFramesForLaunch()
                application.rememberWindowsForLaunch()
                Task { @MainActor in
                    self.windows.closeTransientWindowsWithoutAsking()
                    await self.application.flushPendingPersistenceBeforeQuit()
                    self.hasFinished = true
                    finish(true)
                }
            })
        return true
    }
}
