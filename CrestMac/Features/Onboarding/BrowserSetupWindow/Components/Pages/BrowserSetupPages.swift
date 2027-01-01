import SwiftUI

/// Draws the Mac page for each place and step the core publishes.
@MainActor
struct BrowserSetupPages {
    // MARK: - Variables

    let flow: BrowserOnboardingFlow
    @Binding var shownSpaceID: UUID?
    let openSpace: (UUID) -> Void

    // MARK: - Actions - Shared pages

    func session(for state: SetupFlowState) -> (any BrowserPageSession)? {
        let document: BrowserInternalPage.Document
        switch state.place {
        case .setupStepPlace(let place):
            switch place.step {
            case .home: return BrowserSetupHomeSession(core: flow.manualSetup.core)
            case .bring: document = .bring
            case .spaces: document = .spaces
            case .yourSpace:
                guard let id = state.walk.editedSpaceID else { return nil }
                document = .space(id, first: true)
            default: return nil
            }
        case .setupSourcePlace(let place): document = .review(place.source)
        case .setupSpacePlace(let place): document = .space(place.spaceID, first: false)
        case .setupWelcomePlace: return nil
        }
        return BrowserSetupPageSession(pages: self, document: document, place: state.place)
    }
}

extension BrowserSetupPages: SetupPlaceDrawing {
    // MARK: - Actions - Drawing places

    func welcome(_ place: SetupWelcomePlace) -> EmptyView {
        EmptyView()
    }

    func step(_ place: SetupStepPlace) -> some View {
        place.step.visit(
            with: BrowserSetupStepPage.Drawing(bring: bring, yourSpace: yourSpace, spaces: spaces, home: home))
    }

    func space(_ place: SetupSpacePlace) -> some View {
        spacePage(place.spaceID)
    }

    func source(_ place: SetupSourcePlace) -> some View {
        BrowserSetupSourcePage(flow: flow, shownSpaceID: $shownSpaceID)
    }

    // MARK: - Actions - Drawing steps

    private func bring() -> BrowserSetupBringPage {
        BrowserSetupBringPage(flow: flow)
    }

    @ViewBuilder
    private func yourSpace() -> some View {
        if let spaceID = flow.manualSetup.spaces.first?.spaceID {
            spacePage(spaceID, title: SetupWalkStep.yourSpace.title)
        }
    }

    private func spaces() -> BrowserSetupSpacesPage {
        BrowserSetupSpacesPage(browser: flow.browser, setup: flow.manualSetup, open: openSpace)
    }

    private func home() -> BrowserSetupHomePage {
        BrowserSetupHomePage(core: flow.manualSetup.core)
    }

    private func spacePage(_ spaceID: UUID, title: LocalizedStringResource? = nil) -> BrowserSetupSpacePage {
        BrowserSetupSpacePage(
            editor: BrowserSetupSpaceEditor(flow: flow, spaceID: spaceID), spaceID: spaceID,
            title: title)
    }
}
