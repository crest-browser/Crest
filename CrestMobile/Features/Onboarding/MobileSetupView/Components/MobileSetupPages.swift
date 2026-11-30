import SwiftUI

/// Draws the core's Setup places beside the preview or in a sheet of their own.
struct MobileSetupPages: SetupPlaceVisitor, SetupWalkStepVisitor {
    // MARK: - Variables

    let setup: BrowserManualSetupModel
    let preview: () -> BrowserSessionPreview?
    let standsAlone: Bool
    @Binding var shownSpaceID: UUID?
    let openSpace: (UUID) -> Void
    let previewSpace: (UUID) -> Void
    let prepareCrest: () -> Void

    // MARK: - Actions - Drawing places

    func setupWelcomePlace(_ value: SetupWelcomePlace) -> AnyView {
        AnyView(EmptyView())
    }

    func setupStepPlace(_ value: SetupStepPlace) -> AnyView {
        value.step.visit(with: self)
    }

    func setupSpacePlace(_ value: SetupSpacePlace) -> AnyView {
        guard let space = setup.space(value.spaceID) else { return AnyView(EmptyView()) }
        return AnyView(spacePage(space))
    }

    func setupSourcePlace(_ value: SetupSourcePlace) -> AnyView {
        bring()
    }

    // MARK: - Actions - Drawing steps

    func bring() -> AnyView {
        AnyView(MobileSetupBringPage())
    }

    func yourSpace() -> AnyView {
        guard let space = setup.spaces.first else { return AnyView(EmptyView()) }
        return AnyView(spacePage(space, title: SetupWalkStep.yourSpace.title))
    }

    func spaces() -> AnyView {
        AnyView(BrowserSetupSpacesPage(preview: preview(), setup: setup, open: openSpace))
    }

    func home() -> AnyView {
        AnyView(
            BrowserSetupHomePage(core: setup.core)
                .task {
                    // Wait for the slide before bringing Crest up behind setup.
                    try? await Task.sleep(for: MobileSetupStepsMetrics.prepareDelay)
                    if !Task.isCancelled { prepareCrest() }
                })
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
