import Foundation

// MARK: - Types

/// What an iPhone or iPad window puts away before it shows what a command left
/// it on.
struct MobileCommandPreparation {
    /// Before it shows a tab.
    let forTab: () -> Void
    /// Before it shows a Space.
    let forSpace: () -> Void
}

/// What an iPhone or iPad window does once the core ran a command in it. The
/// core moves the window's tabs, cards and Spaces; the window says whether its
/// page or its tab viewer stands in front.
@MainActor
struct MobileCommandFollowUp {
    // MARK: - Static Variables

    /// Shows the page of the tab the command left the window on, or the tab
    /// viewer when no tab is left. A command a page holds up, or one that
    /// stays on the tab it shows, opens the page all the same.
    static let showsTab = MobileCommandFollowUp { model, preparation, _ in
        model.synchronizePages()
        preparation.forTab()
        model.showSelectedTab()
    }

    /// Follows the card that has the focus now. The cards already on screen
    /// stay as they are, so the window presents nothing again.
    static let showsCard = MobileCommandFollowUp { model, preparation, _ in
        model.synchronizePages()
        preparation.forTab()
        model.synchronizeAddress()
    }

    /// Shows what the window shows in the Space it went to: the tab left there
    /// while its page is loaded, or the Start Page.
    static let showsSpace = MobileCommandFollowUp { model, preparation, _ in
        model.synchronizePages()
        preparation.forSpace()
        model.showSelectedSpace()
    }

    /// Shows the tab or the Space a numbered command led to.
    static let showsNumbered = MobileCommandFollowUp { model, preparation, command in
        let followUp: MobileCommandFollowUp = command.selects == .space ? .showsSpace : .showsTab
        followUp.run(model, preparation, command)
    }

    /// Leaves the window as it is: the command moved no selection and changed
    /// no page, only the order or the folders the views read from the core.
    static let keepsView = MobileCommandFollowUp { _, _, _ in }

    // MARK: - Variables

    /// Shows in a window what a command left it on.
    let run: @MainActor (MobileBrowserRootModel, MobileCommandPreparation, BrowserCommand) -> Void

    // MARK: - Initializers

    private init(run: @escaping @MainActor (MobileBrowserRootModel, MobileCommandPreparation, BrowserCommand) -> Void) {
        self.run = run
    }
}
