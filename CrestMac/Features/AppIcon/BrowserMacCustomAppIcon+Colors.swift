import Foundation

/// The custom icon as a person picks it: three colors, the banners' from the
/// top down, which Crest's color science fits to both of Crest's tiles.
extension BrowserMacCustomAppIcon {
    // MARK: - Static Variables

    /// The icon a person starts from: Crest's own banners, butter, coral and
    /// sky.
    static let starting = BrowserMacCustomAppIcon(colors: [
        CrestBrandPalette.butterComponents.brandColor, CrestBrandPalette.coralComponents.brandColor,
        CrestBrandPalette.skyComponents.brandColor,
    ])

    // MARK: - Variables

    /// The banners' colors as picked, top to bottom.
    var colors: [BrandColor] {
        [picked.top, picked.middle, picked.bottom].map(Self.brandColor)
    }

    // MARK: - Initializers

    /// The icon whose banners wear the first three of `colors` from the top
    /// down, or Crest's own banners without three. On the light tile a
    /// banner stays a step darker than the cream, so it never washes into it,
    /// and on the dark tile each steps lighter, as the palettes' do, so it
    /// keeps clear of the near-black.
    init(colors: [BrandColor]) {
        let banners = colors.count >= 3 ? Array(colors.prefix(3)) : Self.starting.colors
        self.init(
            picked: Self.face(banners), light: Self.face(banners.map(Self.clearedOfLightTile)),
            dark: Self.face(banners.map(Self.liftedForDark)))
    }

    // MARK: - Actions - Shuffling

    /// A fresh icon, as a Space's crest shuffles its colors: a top banner in
    /// one of the light tinctures, as Crest's own and the houses' icons start
    /// light at the top, never the one this icon has, and the two lower ones
    /// Crest's color harmony runs on from it.
    func shuffled() -> BrowserMacCustomAppIcon {
        let top =
            Tincture.all.map(\.color)
            .filter { $0.luminance > BrowserMacCustomAppIconColorMetrics.leastTopLuminance && $0 != colors[0] }
            .randomElement() ?? Self.starting.colors[0]
        return BrowserMacCustomAppIcon(colors: [top] + CrestColorHarmony.run(beside: top))
    }

    // MARK: - Actions - Colors

    /// `colors` as the banners keep them, top to bottom.
    private static func face(_ colors: [BrandColor]) -> Face {
        let swatches = colors.map { Swatch(red: $0.red, green: $0.green, blue: $0.blue) }
        return Face(top: swatches[0], middle: swatches[1], bottom: swatches[2])
    }

    /// `swatch` as Crest's color science works with it.
    private static func brandColor(_ swatch: Swatch) -> BrandColor {
        BrandColor(red: swatch.red, green: swatch.green, blue: swatch.blue, alpha: 1)
    }

    /// `color` no lighter than the step below the cream tile that keeps a
    /// banner clear of it, as Crest's own butter is.
    private static func clearedOfLightTile(_ color: BrandColor) -> BrandColor {
        let perceptual = CrestPerceptualColor(color)
        guard perceptual.lightness > BrowserMacCustomAppIconColorMetrics.lightestOnLight else { return color }
        return CrestPerceptualColor(
            lightness: BrowserMacCustomAppIconColorMetrics.lightestOnLight, chroma: perceptual.chroma,
            hue: perceptual.hue
        ).color
    }

    /// `color` a step lighter for a dark Dock, never darker than reads on it
    /// nor lighter than keeps its hue.
    private static func liftedForDark(_ color: BrandColor) -> BrandColor {
        let metrics = BrowserMacCustomAppIconColorMetrics.self
        let perceptual = CrestPerceptualColor(color)
        let lightness = min(
            max(perceptual.lightness + metrics.darkLift, metrics.darkestOnDark), metrics.lightestOnDark)
        return CrestPerceptualColor(lightness: lightness, chroma: perceptual.chroma, hue: perceptual.hue).color
    }
}

/// How the banners fit each tile, in OKLCH lightness, as the palettes
/// measure: the cream tile sits near 0.95 and Crest's butter, its lightest
/// banner, a step of 0.10 below; the dark variants lift each banner clear of
/// the near-black.
private enum BrowserMacCustomAppIconColorMetrics {
    /// The least luminance a shuffled top banner has: the tinctures a
    /// Space's crest shuffles its light colors from.
    static let leastTopLuminance = 0.42
    static let lightestOnLight = 0.85
    static let darkLift = 0.05
    static let darkestOnDark = 0.48
    static let lightestOnDark = 0.93
}
