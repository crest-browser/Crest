import SwiftUI

extension DesignRgb {
    // MARK: - Variables

    var color: Color {
        Color(
            .sRGB,
            red: Double(red) / 255,
            green: Double(green) / 255,
            blue: Double(blue) / 255,
            opacity: 1
        )
    }

    /// This color as a Space's look is mixed in, for a ground the look's own
    /// colors soften toward.
    var brandColor: BrandColor {
        BrandColor(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }
}
