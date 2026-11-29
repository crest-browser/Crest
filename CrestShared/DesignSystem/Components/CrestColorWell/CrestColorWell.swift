import SwiftUI

/// A circle that wears a color, one color or a gradient, and opens the color
/// popover to change it. Every color Crest lets a person pick sits in one.
struct CrestColorWell<Accessory: View>: View {
    // MARK: - Variables

    let title: LocalizedStringResource
    @Binding var fill: CrestColorFill
    /// How strongly grain lies over the colors, which the popover sets too;
    /// nil for a well without texture.
    var texture: Binding<Double>?
    var diameter: CGFloat
    /// Whether the popover offers minus, plus and the gradient's direction,
    /// for a fill whose shape may change.
    var editsShape: Bool
    /// Whether the popover's colors move together, for a well that keeps it
    /// itself; nil leaves it to the popover, which opens linked.
    var link: Binding<Bool>?
    /// What the colors make, which the popover shows above its wheel as they
    /// change; nil for none.
    var preview: ((CrestColorFill) -> Image)?
    /// Controls of the well's own, which the popover shows under its wheel.
    private let accessory: Accessory

    @State private var isOpen = false
    /// The edge of the well the popover's arrow sits on, which the platform
    /// chooses: below the well on the Mac, above or below as there is room on
    /// a phone or iPad.
    @State private var arrowEdge: Edge? = .bottom

    // MARK: - Initializers

    init(
        title: LocalizedStringResource, fill: Binding<CrestColorFill>, texture: Binding<Double>? = nil,
        diameter: CGFloat = 30, editsShape: Bool = true, link: Binding<Bool>? = nil,
        preview: ((CrestColorFill) -> Image)? = nil, @ViewBuilder accessory: () -> Accessory
    ) {
        self.title = title
        _fill = fill
        self.texture = texture
        self.diameter = diameter
        self.editsShape = editsShape
        self.link = link
        self.preview = preview
        self.accessory = accessory()
    }

    // MARK: - Actions - Drawing

    var body: some View {
        CrestSelectableCard(isSelected: isOpen, accessibilityLabel: Text(title), density: .swatch, tint: nil) {
            isOpen.toggle()
        } content: {
            Circle()
                .fill(fill.style)
                .overlay { Circle().strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
                .frame(width: diameter, height: diameter)
        }
        .crestPopover(isPresented: $isOpen, arrowEdge: arrowEdge) {
            // A phone keeps the picker at the well rather than on a sheet of
            // its own, which would leave it a small card on an empty page.
            CrestColorPopover(
                fill: $fill, texture: texture, editsShape: editsShape, link: link, preview: preview
            ) {
                accessory
            }
            .presentationCompactAdaptation(.popover)
        }
        .modifier(CrestPlatformColorWellPlacement(arrowEdge: $arrowEdge))
        .accessibilityValue(Text(fill.isGradient ? "Gradient" : "Color"))
        .help(Text(title))
    }
}

extension CrestColorWell where Accessory == EmptyView {
    // MARK: - Initializers

    /// The well whose popover has no controls of the well's own.
    init(
        title: LocalizedStringResource, fill: Binding<CrestColorFill>, texture: Binding<Double>? = nil,
        diameter: CGFloat = 30, editsShape: Bool = true,
        preview: ((CrestColorFill) -> Image)? = nil
    ) {
        self.init(
            title: title, fill: fill, texture: texture, diameter: diameter,
            editsShape: editsShape, preview: preview
        ) {
            EmptyView()
        }
    }
}

#if DEBUG
    #Preview("Color wells") {
        @Previewable @State var background = CrestColorFill([.indigo, .sky], kind: .linear, degrees: 90)
        @Previewable @State var accent = CrestColorFill(.sand)
        HStack(spacing: 24) {
            CrestColorWell(title: "Color", fill: $background)
            CrestColorWell(title: "Accent", fill: $accent)
        }
        .padding(40)
    }
#endif
