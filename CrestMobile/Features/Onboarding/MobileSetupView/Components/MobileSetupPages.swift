import SwiftUI

/// Draws the core's Setup places beside the preview or in a sheet of their own.
@MainActor
struct MobileSetupPages {
    // MARK: - Variables

    let setup: BrowserManualSetupModel
    let preview: () -> BrowserSessionPreview?
    let standsAlone: Bool
    @Binding var shownSpaceID: UUID?
    let openSpace: (UUID) -> Void
    let previewSpace: (UUID) -> Void
    let prepareCrest: () -> Void
}

extension MobileSetupPages: SetupPlaceDrawing {
    // MARK: - Actions - Drawing places

    func welcome(_ place: SetupWelcomePlace) -> EmptyView {
        EmptyView()
    }

    func step(_ place: SetupStepPlace) -> some View {
        place.step.visit(
            with: BrowserSetupStepPage.Drawing(bring: bring, yourSpace: yourSpace, spaces: spaces, home: home))
    }

    @ViewBuilder
    func space(_ place: SetupSpacePlace) -> some View {
        if let space = setup.space(place.spaceID) {
            spacePage(space)
        }
    }

    func source(_ place: SetupSourcePlace) -> MobileSetupBringPage {
        bring()
    }

    // MARK: - Actions - Drawing steps

    private func bring() -> MobileSetupBringPage {
        MobileSetupBringPage()
    }

    @ViewBuilder
    private func yourSpace() -> some View {
        if let space = setup.spaces.first {
            spacePage(space, title: SetupWalkStep.yourSpace.title)
        }
    }

    private func spaces() -> BrowserSetupSpacesPage {
        BrowserSetupSpacesPage(preview: preview(), setup: setup, open: openSpace)
    }

    private func home() -> some View {
        BrowserSetupHomePage(core: setup.core)
            .task {
                // Wait for the slide before bringing Crest up behind setup.
                try? await Task.sleep(for: MobileSetupStepsMetrics.prepareDelay)
                if !Task.isCancelled { prepareCrest() }
            }
    }

    private func spacePage(_ space: SetupDraftSpace, title: LocalizedStringResource? = nil) -> some View {
        BrowserSetupSpacePage(
            editor: BrowserSetupSpaceEditor(setup: setup, spaceID: space.spaceID), spaceID: space.spaceID,
            title: title, icon: standsAlone ? BrowserSpaceIdentity(draft: space) : nil,
            preview: standsAlone ? { previewSpace(space.spaceID) } : nil
        )
        .onAppear { shownSpaceID = space.spaceID }
    }
}
