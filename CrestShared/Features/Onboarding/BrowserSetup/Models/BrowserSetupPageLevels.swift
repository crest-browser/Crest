/// The pages laid out together for a slide, with a nested page above the page that opened it.
struct BrowserSetupPageLevels: SetupPlaceVisitor {
    // MARK: - Actions - Laying out pages

    func setupWelcomePlace(_ value: SetupWelcomePlace) -> [SetupPlace] {
        []
    }

    func setupStepPlace(_ value: SetupStepPlace) -> [SetupPlace] {
        [.setupStepPlace(value)]
    }

    func setupSpacePlace(_ value: SetupSpacePlace) -> [SetupPlace] {
        [.setupStepPlace(SetupStepPlace(step: .spaces)), .setupSpacePlace(value)]
    }

    func setupSourcePlace(_ value: SetupSourcePlace) -> [SetupPlace] {
        [.setupStepPlace(SetupStepPlace(step: .bring)), .setupSourcePlace(value)]
    }
}
