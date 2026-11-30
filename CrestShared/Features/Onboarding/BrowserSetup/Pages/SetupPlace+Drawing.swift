import SwiftUI

/// Draws each Setup place with its own view type.
@MainActor
protocol SetupPlaceDrawing {
    associatedtype Welcome: View
    associatedtype Step: View
    associatedtype Space: View
    associatedtype Source: View

    func welcome(_ place: SetupWelcomePlace) -> Welcome
    func step(_ place: SetupStepPlace) -> Step
    func space(_ place: SetupSpacePlace) -> Space
    func source(_ place: SetupSourcePlace) -> Source
}

extension SetupPlace {
    @MainActor
    @ViewBuilder
    func drawn<D: SetupPlaceDrawing>(by drawer: D) -> some View {
        switch self {
        case .setupWelcomePlace(let place): drawer.welcome(place)
        case .setupStepPlace(let place): drawer.step(place)
        case .setupSpacePlace(let place): drawer.space(place)
        case .setupSourcePlace(let place): drawer.source(place)
        }
    }
}
