import SwiftUI

/// Gives the step visitor one result type while keeping each page's view type.
enum BrowserSetupStepPage<Bring: View, YourSpace: View, Spaces: View, Home: View>: View {
    case bring(Bring)
    case yourSpace(YourSpace)
    case spaces(Spaces)
    case home(Home)

    // MARK: - Types

    struct Drawing: SetupWalkStepVisitor {
        // MARK: - Variables

        private let drawBring: () -> Bring
        private let drawYourSpace: () -> YourSpace
        private let drawSpaces: () -> Spaces
        private let drawHome: () -> Home

        // MARK: - Initializers

        init(
            bring: @escaping () -> Bring, yourSpace: @escaping () -> YourSpace, spaces: @escaping () -> Spaces,
            home: @escaping () -> Home
        ) {
            drawBring = bring
            drawYourSpace = yourSpace
            drawSpaces = spaces
            drawHome = home
        }

        // MARK: - Actions - Drawing

        func bring() -> BrowserSetupStepPage { .bring(drawBring()) }
        func yourSpace() -> BrowserSetupStepPage { .yourSpace(drawYourSpace()) }
        func spaces() -> BrowserSetupStepPage { .spaces(drawSpaces()) }
        func home() -> BrowserSetupStepPage { .home(drawHome()) }
    }

    // MARK: - Actions - Drawing

    var body: some View {
        switch self {
        case .bring(let page): page
        case .yourSpace(let page): page
        case .spaces(let page): page
        case .home(let page): page
        }
    }
}
