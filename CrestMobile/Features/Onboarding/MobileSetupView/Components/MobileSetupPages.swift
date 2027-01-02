import SwiftUI

/// Draws the core's Setup places beside the preview or in a sheet of their own.
@MainActor
struct MobileSetupPages {
    // MARK: - Variables

    let setup: BrowserManualSetupModel
    let browser: BrowserStore
    let standsAlone: Bool
    @Binding var shownSpaceID: UUID?
    let openSpace: (UUID) -> Void
    let previewSpace: (UUID) -> Void
    let prepareCrest: () -> Void

    // MARK: - Actions - Drawing places

    @ViewBuilder
    func page(at place: SetupPlace) -> some View {
        switch place {
        case .setupWelcomePlace: EmptyView()
        case .setupSourcePlace: bring()
        case .setupSpacePlace(let editor):
            if let space = setup.space(editor.spaceID) { spacePage(space) }
        case .setupStepPlace(let step):
            step.step.visit(
                with: BrowserSetupStepPage.Drawing(bring: bring, yourSpace: yourSpace, spaces: spaces, home: home))
        }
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
        BrowserSetupSpacesPage(browser: browser, setup: setup, open: openSpace)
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
        let customization = Binding {
            setup.space(space.spaceID)?.customization ?? space.customization
        } set: { value in
            setup.customize(space.spaceID, as: value)
        }
        return BrowserSetupSpacePage(
            customization: customization,
            title: title, icon: standsAlone ? BrowserSpaceIdentity(draft: space) : nil,
            preview: standsAlone ? { previewSpace(space.spaceID) } : nil
        )
        .onAppear { shownSpaceID = space.spaceID }
    }
}
