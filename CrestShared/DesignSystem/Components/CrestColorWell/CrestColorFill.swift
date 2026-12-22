import SwiftUI

/// A color as a person picks it in Crest: one color, or a gradient of two or
/// three that runs as `kind` toward `degrees`. Anything SwiftUI fills, strokes
/// or tints can wear it.
struct CrestColorFill: Equatable, Sendable {
    // MARK: - Static Variables

    /// The most colors a gradient holds.
    static let maximumColors = 3

    // MARK: - Variables

    /// The colors in order, from one to `maximumColors`.
    private(set) var colors: [BrandColor]
    var kind: CrestGradientKind
    /// Where a linear or angular gradient runs: 0 left to right, 90 top to
    /// bottom, as a Space's gradient angle does.
    var degrees: Double

    /// Whether the fill is a gradient rather than one color.
    var isGradient: Bool { colors.count > 1 }
    var canAddColor: Bool { colors.count < Self.maximumColors }
    var canRemoveColor: Bool { colors.count > 1 }

    /// The fill as SwiftUI draws it: its one color, or its gradient.
    var style: AnyShapeStyle {
        kind.style(of: colors, toward: degrees)
    }

    /// The fill a step off itself, each color shaded as the harmony shades
    /// it, running the same way.
    var shaded: CrestColorFill {
        CrestColorFill(colors.map(CrestColorHarmony.shade(of:)), kind: kind, degrees: degrees)
    }

    // MARK: - Initializers

    /// `colors` as a fill, keeping the first `maximumColors`. An empty list
    /// is the default neutral gray.
    init(_ colors: [BrandColor], kind: CrestGradientKind = .linear, degrees: Double = 90) {
        let kept = Array(colors.prefix(Self.maximumColors))
        self.colors = kept.isEmpty ? [BrandColor.folderDefault] : kept
        self.kind = kind
        self.degrees = degrees
    }

    init(_ color: BrandColor) {
        self.init([color])
    }

    // MARK: - Mutators

    /// Sets the color at `index`, when the fill holds one there.
    mutating func set(_ color: BrandColor, at index: Int) {
        guard colors.indices.contains(index) else { return }
        colors[index] = color
    }

    /// Adds `color` at the end, while the fill holds fewer than
    /// `maximumColors`.
    mutating func add(_ color: BrandColor) {
        guard canAddColor else { return }
        colors.append(color)
    }

    /// Takes out the color at `index`, keeping at least one.
    mutating func remove(at index: Int) {
        guard canRemoveColor, colors.indices.contains(index) else { return }
        colors.remove(at: index)
    }
}
