import SwiftUI

/// The native setup flow and live preview behind the shared step pages.
@MainActor
struct BrowserSetupPages {
    // MARK: - Types

    /// Resolve a single snapshot of the walk. The native welcome has no page.
    private struct Session: SetupPlaceVisitor, SetupWalkStepVisitor {
        typealias Result = (any BrowserPageSession)?

        // MARK: - Variables

        let pages: BrowserSetupPages
        let state: SetupFlowState

        // MARK: - Actions - Opening

        func setupWelcomePlace(_ value: SetupWelcomePlace) -> Result { nil }
        func setupStepPlace(_ value: SetupStepPlace) -> Result { value.step.visit(with: self) }
        func setupSourcePlace(_ value: SetupSourcePlace) -> Result { page(.review(value.source)) }
        func setupSpacePlace(_ value: SetupSpacePlace) -> Result { page(.space(value.spaceID, first: false)) }

        func bring() -> Result { page(.bring) }
        func spaces() -> Result { page(.spaces) }
        func home() -> Result { BrowserSetupHomeSession(core: pages.flow.manualSetup.core) }

        func yourSpace() -> Result {
            guard let id = state.walk.editedSpaceID else { return nil }
            return page(.space(id, first: true))
        }

        private func page(_ document: BrowserInternalPage.Document) -> BrowserSetupPageSession {
            BrowserSetupPageSession(pages: pages, document: document, place: state.place)
        }
    }

    // MARK: - Variables

    let flow: BrowserOnboardingFlow
    @Binding var shownSpaceID: UUID?
    let openSpace: (UUID) -> Void

    // MARK: - Actions - Opening

    func session(for state: SetupFlowState) -> (any BrowserPageSession)? {
        state.place.visit(with: Session(pages: self, state: state))
    }
}
