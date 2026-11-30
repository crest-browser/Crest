import SwiftUI

/// Draws the Mac page for each place and step the core publishes.
struct BrowserSetupPages: SetupPlaceVisitor, SetupWalkStepVisitor {
    // MARK: - Variables

    let flow: BrowserOnboardingFlow
    @Binding var shownSpaceID: UUID?
    let openSpace: (UUID) -> Void

    // MARK: - Actions - Drawing places

    func setupWelcomePlace(_ value: SetupWelcomePlace) -> AnyView {
        AnyView(EmptyView())
    }

    func setupStepPlace(_ value: SetupStepPlace) -> AnyView {
        value.step.visit(with: self)
    }

    func setupSpacePlace(_ value: SetupSpacePlace) -> AnyView {
        AnyView(spacePage(value.spaceID))
    }

    func setupSourcePlace(_ value: SetupSourcePlace) -> AnyView {
        AnyView(BrowserSetupSourcePage(flow: flow, shownSpaceID: $shownSpaceID))
    }

    // MARK: - Actions - Drawing steps

    func bring() -> AnyView {
        AnyView(BrowserSetupBringPage(flow: flow))
    }

    func yourSpace() -> AnyView {
        guard let spaceID = flow.manualSetup.spaces.first?.spaceID else { return AnyView(EmptyView()) }
        return AnyView(spacePage(spaceID, title: SetupWalkStep.yourSpace.title))
    }

    func spaces() -> AnyView {
        AnyView(
            BrowserSetupSpacesPage(
                preview: flow.setupPreview, setup: flow.manualSetup, incomingSpaceIDs: flow.incomingSpaceIDs,
                open: openSpace))
    }

    func home() -> AnyView {
        AnyView(BrowserSetupHomePage(core: flow.manualSetup.core))
    }

    private func spacePage(_ spaceID: UUID, title: LocalizedStringResource? = nil) -> some View {
        BrowserSetupSpacePage(
            editor: BrowserSetupSpaceEditor(flow: flow, spaceID: spaceID), spaceID: spaceID,
            title: title)
    }
}
