import SwiftUI

/// What a layout control's plate stands on as it grows into its list, the
/// Space Selector's or the Extensions button's: the shown Space's colour in
/// shade, with its border and shadow, filling in as the plate grows.
struct BrowserLayoutPlateSurface: View {
    // MARK: - Static Variables

    /// The plate's shade of the Space's colour, as a share of it.
    static let shade = 0.62

    // MARK: - Variables

    let browser: BrowserStore
    /// Whether the plate stands grown, rather than as its control.
    let isGrown: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Actions - Presentation

    var body: some View {
        let shape = BrowserLayoutSpaceSelector.fieldShape
        let color = browser.shownSpace?.settings.look.primaryColor ?? SpaceBranding.fallbackColor
        let shade = Self.shade
        shape
            .fill(
                BrandColor(red: color.red * shade, green: color.green * shade, blue: color.blue * shade, alpha: 1).color
            )
            // It takes the next Space's colour as the window switches.
            .animation(CrestMotion.spaceSwipe.unlessReducingMotion(reduceMotion), value: browser.selectedSpaceID)
            .overlay { shape.strokeBorder(CrestColor.subtleBorder, lineWidth: 0.5) }
            .opacity(isGrown ? 1 : 0)
            .shadow(color: .black.opacity(isGrown ? 0.5 : 0), radius: isGrown ? 20 : 0, y: isGrown ? 14 : 0)
    }
}
