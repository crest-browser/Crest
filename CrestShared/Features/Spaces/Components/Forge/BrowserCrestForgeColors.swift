import SwiftUI

/// A part of the crest that wears a color of its own.
struct BrowserCrestForgeLayer: Hashable, Identifiable, Sendable {
    // MARK: - Static Variables

    static let field = BrowserCrestForgeLayer(
        slot: 0, title: "Field", crestStep: .shape,
        crestHint: "Choose a shape to color its field", draws: { $0.backplate != .none })
    static let secondField = BrowserCrestForgeLayer(
        slot: 1, title: "Second field", crestStep: .field,
        crestHint: "Divide the field to use a second color",
        draws: { $0.backplate != .none && $0.fieldDivision != .plain })
    static let band = BrowserCrestForgeLayer(
        slot: 2, title: "Band", crestStep: .band,
        crestHint: "Choose a band to color it", draws: { $0.backplate != .none && $0.ordinary != .none })
    static let emblem = BrowserCrestForgeLayer(
        slot: 3, title: "Emblem", crestStep: .emblem,
        crestHint: "Choose an emblem to color it", draws: { $0.resolvedCharge.kind != .none }, isIconFigure: true)
    static let border = BrowserCrestForgeLayer(
        slot: 4, title: "Border", crestStep: .border,
        crestHint: "Choose a border to color it", draws: { $0.trim != .none })
    static let edge = BrowserCrestForgeLayer(
        slot: 5, title: "Edge", crestStep: .shape,
        crestHint: "Give the shape an edge to color it",
        draws: { $0.backplate != .none && ($0.edgeWidth > 0 || $0.showsOutline) })

    /// Every layer, in the order its swatches show and its palette entries sit.
    static let all: [BrowserCrestForgeLayer] = [field, secondField, band, emblem, border, edge]

    // MARK: - Variables

    /// The layer's entry in a crest palette with a color for each layer.
    let slot: Int
    let title: LocalizedStringResource

    /// The step that gives a crest this layer, and what to do there, for a
    /// crest that doesn't draw it.
    let crestStep: BrowserCrestStudioStep
    let crestHint: LocalizedStringResource

    /// Whether a crest draws this layer.
    let draws: @Sendable (SpaceCrest) -> Bool

    /// Whether the layer is the figure an icon draws in place of a crest.
    let isIconFigure: Bool

    var id: Int { slot }

    // MARK: - Initializers

    private init(
        slot: Int, title: LocalizedStringResource, crestStep: BrowserCrestStudioStep,
        crestHint: LocalizedStringResource,
        draws: @escaping @Sendable (SpaceCrest) -> Bool, isIconFigure: Bool = false
    ) {
        self.slot = slot
        self.title = title
        self.crestStep = crestStep
        self.crestHint = crestHint
        self.draws = draws
        self.isIconFigure = isIconFigure
    }

    // MARK: - Actions - Drawing

    /// The layers whose colors `branding`'s stage shows: every layer of a
    /// crest, drawn or not, or an icon's one figure.
    static func shown(by branding: SpaceBranding) -> [BrowserCrestForgeLayer] {
        branding.iconStyle == .layeredCrest ? all : all.filter(\.isIconFigure)
    }

    /// The layer's name on `branding`'s stage: an icon's figure is its color.
    func title(in branding: SpaceBranding) -> LocalizedStringResource {
        branding.iconStyle == .layeredCrest || !isIconFigure ? title : "Color"
    }

    /// Whether `branding` draws this layer at all. An icon draws only its
    /// figure.
    func isDrawn(by branding: SpaceBranding) -> Bool {
        branding.iconStyle == .layeredCrest ? draws(branding.crest) : isIconFigure
    }

    /// The step that gives `branding` this layer: an icon becomes a crest
    /// under Emblem first.
    func enablingStep(for branding: SpaceBranding) -> BrowserCrestStudioStep {
        branding.iconStyle == .layeredCrest ? crestStep : .emblem
    }

    /// What to do to draw this layer in `branding`.
    func enablingHint(for branding: SpaceBranding) -> LocalizedStringResource {
        branding.iconStyle == .layeredCrest ? crestHint : "Choose Crest under Emblem to color the crest"
    }

    // MARK: - Actions - Identity

    static func == (lhs: BrowserCrestForgeLayer, rhs: BrowserCrestForgeLayer) -> Bool {
        lhs.slot == rhs.slot
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(slot)
    }
}

extension SpaceBranding {
    // MARK: - Crest layers

    /// The fill `layer` wears; an icon's figure wears the Accent.
    func forgeFill(of layer: BrowserCrestForgeLayer) -> DrawnFill {
        choices.crestLayers[layer.slot].fill
    }

    /// Paints `layer` with `fill`, a color or a gradient, and nothing else.
    mutating func setForgeFill(_ fill: ColorFill, of layer: BrowserCrestForgeLayer) {
        self = edited(
            by: .crestLayerFillEdit(CrestLayerFillEdit(layer: CrestLayer.all[layer.slot], fill: fill)))
    }
}
