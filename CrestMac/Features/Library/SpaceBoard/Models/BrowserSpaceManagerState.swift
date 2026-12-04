import Foundation
import Observation

/// How the Space manager stands over a window, and what it shows besides
/// its cards: the Space whose settings stand beside its card, and the
/// Settings state that page reads, kept from one Space to the next as a
/// Settings tab keeps it, and the deletion waiting to be confirmed. The
/// window's model owns it, so the window's own view recedes under the Space
/// manager, and the window's sidebar opens a Space's settings in it as the
/// cards do.
@Observable
@MainActor
final class BrowserSpaceManagerState {
    // MARK: - Variables

    /// Whether the Space manager stands over the window, from the moment it
    /// starts to come in until it has gone.
    private(set) var isPresented = false
    /// Whether the Space manager covers the window, which its crossfade
    /// moves toward as it comes and goes.
    private(set) var covers = false
    /// Whether the window's own view is out of sight under the Space
    /// manager, once the crossfade has covered it.
    private(set) var hidesWindow = false
    /// Whether the cards show: from the moment the Space manager starts to
    /// come in, already there, until it starts to go, when they fade with
    /// the crossfade.
    private(set) var showsBoard = false

    /// The Space whose settings show beside its card, or nil while every card
    /// lies on the board.
    private(set) var editedSpaceID: UUID?
    /// What the Space's page of Settings reads: the page it shows, and the
    /// name waiting to be put into editing.
    let settings = BrowserSettingsTabState()
    /// The Space a card's trash asked to delete, waiting for the person to
    /// confirm it.
    var pendingDeletion: BrowserSpaceDeletionRequest?

    // MARK: - Actions - Presenting

    /// Puts the Space manager over the window, still clear but for its
    /// cards, to come in.
    func beginPresenting() {
        isPresented = true
        showsBoard = true
    }

    /// Moves the crossfade toward covering the window, or toward the window,
    /// the cards going with it.
    func cover(_ covers: Bool) {
        self.covers = covers
        if !covers { showsBoard = false }
    }

    /// Puts the window's own view out of sight once the crossfade covered it.
    func finishCovering() {
        hidesWindow = true
    }

    /// Brings the window's own view back under the Space manager, as it is
    /// about to go.
    func revealWindow() {
        hidesWindow = false
    }

    /// Takes the Space manager from the window once it has gone.
    func finishDismissing() {
        isPresented = false
        stopEditing()
    }

    // MARK: - Actions - Editing

    /// Shows the Space's settings beside its card, on `tab` or the page last
    /// shown, asking the page for `intent` on arrival.
    func edit(_ spaceID: UUID, tab: BrowserSpaceSettingsTab? = nil, intent: BrowserSettingsSpaceIntent = .none) {
        settings.showSpace(spaceID, tab: tab ?? settings.spaceTab, intent: intent)
        editedSpaceID = spaceID
    }

    /// Lays the edited Space's card back among the others.
    func stopEditing() {
        editedSpaceID = nil
    }
}
