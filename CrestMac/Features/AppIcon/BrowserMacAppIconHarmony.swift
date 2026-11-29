import Foundation

/// A way of arranging the custom icon's banners around the top one, as
/// Crest's own icons do, worked in OKLCH so a hue turn keeps the lightness
/// the eye sees.
///
/// - The top banner shows most and keeps the person's color; the two
///   chevrons below take steps of hue, lightness and chroma from it.
/// - Lightness steps lighter from a dark or middling top banner and darker
///   from a light one, the way River and Sun ramp and Crest's own butter
///   falls to coral and sky.
/// - Heraldry never lays a color on a color without a metal between, so the
///   heraldic arrangement ends on gold, or on silver beside a gold top.
/// - A darker yellow or orange turns toward red rather than into olive, as
///   Sun's banners do, since mud is the color people like least.
/// - Neighboring banners always stand apart by at least
///   `leastDifference` in OKLab, by stepping the lower one further.
struct BrowserMacAppIconHarmony: Hashable, Sendable, Identifiable {
    // MARK: - Static Variables

    static let analogous = BrowserMacAppIconHarmony(
        name: "analogous", title: "Analogous", systemImage: "circle.hexagonpath",
        steps: [Step(turn: -28, lightness: 0.16, chroma: 0.95), Step(turn: -56, lightness: 0.32, chroma: 0.8)])
    static let monochrome = BrowserMacAppIconHarmony(
        name: "monochrome", title: "Monochrome", systemImage: "circle.lefthalf.filled",
        steps: [Step(turn: 0, lightness: 0.2, chroma: 0.85), Step(turn: 0, lightness: 0.4, chroma: 0.65)])
    /// Crest's own: a warm neighbor and the far side of the wheel.
    static let splitComplementary = BrowserMacAppIconHarmony(
        name: "splitComplementary", title: "Split Complementary", systemImage: "triangle",
        steps: [Step(turn: -54, lightness: 0.17, chroma: 1.15), Step(turn: 154, lightness: 0.12, chroma: 0.7)])
    static let triadic = BrowserMacAppIconHarmony(
        name: "triadic", title: "Triadic", systemImage: "circle.grid.3x3",
        steps: [Step(turn: 120, lightness: 0.16, chroma: 0.8), Step(turn: 240, lightness: 0.08, chroma: 0.7)])
    static let heraldic = BrowserMacAppIconHarmony(
        name: "heraldic", title: "Heraldic", systemImage: "shield.lefthalf.filled",
        steps: [Step(turn: 8, lightness: 0.2, chroma: 0.9), Step(turn: 0, lightness: 0, chroma: 0, isMetal: true)])
    static let all: [BrowserMacAppIconHarmony] = [analogous, monochrome, splitComplementary, triadic, heraldic]

    // MARK: - Types

    /// How a banner stands from the top one: its hue turned by `turn`
    /// degrees, its lightness `lightness` further on, and `chroma` times the
    /// top's chroma; or, when `isMetal`, a heraldic metal.
    struct Step: Hashable, Sendable {
        var turn: Double
        var lightness: Double
        var chroma: Double
        var isMetal = false
    }

    // MARK: - Variables

    let name: String
    let title: LocalizedStringResource
    let systemImage: String
    private let steps: [Step]

    var id: String { name }

    // MARK: - Initializers

    private init(name: String, title: LocalizedStringResource, systemImage: String, steps: [Step]) {
        self.name = name
        self.title = title
        self.systemImage = systemImage
        self.steps = steps
    }

    // MARK: - Actions - Lookup

    /// The harmony `name` names, or nil for none or an unknown name.
    static func named(_ name: String?) -> BrowserMacAppIconHarmony? {
        all.first { $0.name == name }
    }

    // MARK: - Actions - Arranging

    /// The three banners' colors from the top down, `top` first.
    func arranged(beside top: BrandColor) -> [BrandColor] {
        let metrics = BrowserMacAppIconHarmonyMetrics.self
        let base = CrestPerceptualColor(top)
        let direction: Double = base.lightness < metrics.lighterBelow ? 1 : -1
        var placed = [base]
        for step in steps {
            let previous = placed[placed.count - 1]
            var color =
                step.isMetal
                ? metal(beside: base)
                : CrestPerceptualColor(
                    lightness: clamped(base.lightness + direction * step.lightness),
                    chroma: base.chroma * step.chroma, hue: (base.degrees + step.turn) / 360)
            var turns = 0
            while turns < metrics.mudSteps, color.isMuddy {
                color = CrestPerceptualColor(
                    lightness: color.lightness, chroma: color.chroma, hue: color.hue - metrics.mudTurn / 360)
                turns += 1
            }
            var nudges = 0
            var away = direction
            while nudges < metrics.differenceSteps, Self.difference(color, previous) < metrics.leastDifference {
                var lightness = clamped(color.lightness + away * metrics.differenceNudge)
                // Held at the darkest or lightest, the banner crosses to the
                // far side of the one above, and steps on from there.
                if lightness == color.lightness {
                    away = -away
                    lightness = clamped(previous.lightness + away * metrics.leastDifference)
                }
                color = CrestPerceptualColor(lightness: lightness, chroma: color.chroma, hue: color.hue)
                nudges += 1
            }
            placed.append(color)
        }
        return [top] + placed.dropFirst().map(\.color)
    }

    /// A top banner for a fresh icon: a random hue at a lightness and chroma
    /// that suit a banner, turned away from mud.
    static func randomTop() -> BrandColor {
        randomBanner().color
    }

    /// Three banners' colors for a fresh icon, each picked on its own rather
    /// than arranged by a harmony, and each standing apart from the others by
    /// at least `leastDifference`, as arranged neighbors do.
    static func randomBanners() -> [BrandColor] {
        var placed: [CrestPerceptualColor] = []
        while placed.count < 3 {
            placed.append(randomBanner(apartFrom: placed))
        }
        return placed.map(\.color)
    }

    /// A random hue at a lightness and chroma that suit a banner, picked
    /// again while it is muddy or too like one of `others`.
    private static func randomBanner(apartFrom others: [CrestPerceptualColor] = []) -> CrestPerceptualColor {
        let metrics = BrowserMacAppIconHarmonyMetrics.self
        func pick() -> CrestPerceptualColor {
            CrestPerceptualColor(
                lightness: Double.random(in: metrics.shuffledLightness),
                chroma: Double.random(in: metrics.shuffledChroma), hue: Double.random(in: 0..<360) / 360)
        }
        var color = pick()
        var tries = 1
        while tries < metrics.shuffleTries,
            color.isMuddy || others.contains(where: { difference(color, $0) < metrics.leastDifference })
        {
            color = pick()
            tries += 1
        }
        return color
    }

    /// Gold, as Iron lays it beside gray, or silver beside a gold top banner.
    private func metal(beside base: CrestPerceptualColor) -> CrestPerceptualColor {
        let metrics = BrowserMacAppIconHarmonyMetrics.self
        let isGolden = metrics.goldenHues.contains(base.degrees) && base.chroma >= metrics.grayChroma
        return isGolden ? metrics.argent : metrics.or
    }

    /// `lightness` within what still reads as a banner on either tile.
    private func clamped(_ lightness: Double) -> Double {
        let metrics = BrowserMacAppIconHarmonyMetrics.self
        return min(max(lightness, metrics.darkest), metrics.lightest)
    }

    /// How far apart two colors look: their distance in OKLab.
    private static func difference(_ first: CrestPerceptualColor, _ second: CrestPerceptualColor) -> Double {
        let (a, b) = (first.degrees * .pi / 180, second.degrees * .pi / 180)
        return sqrt(
            pow(first.lightness - second.lightness, 2)
                + pow(first.chroma * cos(a) - second.chroma * cos(b), 2)
                + pow(first.chroma * sin(a) - second.chroma * sin(b), 2))
    }
}

// MARK: - Hashable

extension BrowserMacAppIconHarmony {
    /// Each arrangement is the one its name names.
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.name == rhs.name }

    func hash(into hasher: inout Hasher) { hasher.combine(name) }
}

/// The harmony's tuned values, from Crest's own icons measured in OKLCH.
private enum BrowserMacAppIconHarmonyMetrics {
    /// A top banner darker than this takes lighter banners below it.
    static let lighterBelow = 0.6
    /// The darkest and lightest a banner may be, the lightest still clear
    /// of the cream tile.
    static let darkest = 0.28
    static let lightest = 0.88
    /// The least OKLab distance between neighboring banners, and how a
    /// banner steps to reach it.
    static let leastDifference = 0.10
    static let differenceNudge = 0.04
    static let differenceSteps = 6
    /// How a muddy banner turns toward red, in degrees, and how often.
    static let mudTurn = 8.0
    static let mudSteps = 10
    /// Heraldry's metals: gold, or, and silver, argent.
    static let or = CrestPerceptualColor(lightness: 0.80, chroma: 0.13, hue: 85.0 / 360)
    static let argent = CrestPerceptualColor(lightness: 0.78, chroma: 0.012, hue: 250.0 / 360)
    /// The hues that already read as gold, and the chroma below which a top
    /// banner is gray.
    static let goldenHues = 60.0...110.0
    static let grayChroma = 0.03
    /// A shuffled banner's lightness and chroma, and how often a shuffle
    /// picks again for one that is muddy or too like the banner above.
    static let shuffledLightness = 0.4...0.82
    static let shuffledChroma = 0.08...0.16
    static let shuffleTries = 12
}
