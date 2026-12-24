import SwiftUI

extension Color {
    // MARK: - Actions - Contrast

    /// White or black, whichever a glyph or a count reads better in over this
    /// color in `colorScheme`, as the core measures a mark on its tile.
    func readableForeground(colorScheme: ColorScheme) -> Color {
        solid(in: colorScheme).markTone.color
    }

    /// White or black, whichever a glyph or a count reads better in over this
    /// color as `environment` resolves it.
    func readableForeground(environment: EnvironmentValues) -> Color {
        BrandColor(resolve(in: environment)).markTone.color
    }

    /// White or black, whichever reads better over this color in
    /// `colorScheme` as APCA measures it, as every Space's text is measured.
    func perceptualForeground(in colorScheme: ColorScheme) -> Color {
        solid(in: colorScheme).readableTone.color
    }

    /// The contrast of this foreground, composited by its own opacity, over
    /// `background` as `environment` resolves both.
    func contrastRatio(over background: Color, environment: EnvironmentValues) -> Double {
        let resolvedForeground = resolve(in: environment)
        let resolvedBackground = background.resolve(in: environment)
        let backgroundLuminance = resolvedBackground.relativeLuminance
        let foregroundLuminance = resolvedForeground.relativeLuminance
        let foregroundOpacity = Double(resolvedForeground.opacity)
        let compositedForegroundLuminance =
            foregroundLuminance * foregroundOpacity
            + backgroundLuminance * (1 - foregroundOpacity)
        return (Swift.max(compositedForegroundLuminance, backgroundLuminance) + 0.05)
            / (Swift.min(compositedForegroundLuminance, backgroundLuminance) + 0.05)
    }

    private func solid(in colorScheme: ColorScheme) -> BrandColor {
        var environment = EnvironmentValues()
        environment.colorScheme = colorScheme
        return BrandColor(resolve(in: environment))
    }
}

extension SpaceTextTone {
    // MARK: - Variables

    /// The color a mark or text of this tone draws in.
    fileprivate var color: Color { readsLight ? .white : .black }
}

extension Color.Resolved {
    // MARK: - Variables

    /// The colour's relative luminance, as WCAG contrast measures it.
    fileprivate var relativeLuminance: Double {
        0.2126 * Double(linearRed)
            + 0.7152 * Double(linearGreen)
            + 0.0722 * Double(linearBlue)
    }
}
