import SwiftUI

/// The brand paper each Setup chip wears.
struct BrowserSetupStepColors: SetupWalkStepVisitor {
    // MARK: - Actions - Coloring

    func bring() -> Color { CrestBrandPalette.sky }
    func yourSpace() -> Color { CrestBrandPalette.coral }
    func spaces() -> Color { CrestBrandPalette.sage }
    func home() -> Color { CrestBrandPalette.butter }
}
