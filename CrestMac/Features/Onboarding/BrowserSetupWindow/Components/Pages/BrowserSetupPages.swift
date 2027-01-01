import SwiftUI

/// Draws the Mac page for each place and step the core publishes.
@MainActor
struct BrowserSetupPages {
    // MARK: - Variables

    let flow: BrowserOnboardingFlow
    @Binding var shownSpaceID: UUID?
    let openSpace: (UUID) -> Void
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
        BrowserSetupSpacesPage(
            preview: flow.setupPreview, setup: flow.manualSetup, incomingSpaceIDs: flow.incomingSpaceIDs,
            open: openSpace)
    }

    private func home() -> BrowserDesktopHomePage {
        BrowserDesktopHomePage(core: flow.manualSetup.core)
    }

    private func spacePage(_ spaceID: UUID, title: LocalizedStringResource? = nil) -> BrowserSetupSpacePage {
        BrowserSetupSpacePage(
            editor: BrowserSetupSpaceEditor(flow: flow, spaceID: spaceID), spaceID: spaceID,
            title: title)
    }
}
