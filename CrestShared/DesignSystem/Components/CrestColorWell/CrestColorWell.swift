import SwiftUI

/// A circle that wears a color, one color or a gradient, and opens the color
/// popover to change it. Every color Crest lets a person pick sits in one.
struct CrestColorWell: View {
    // MARK: - Types

    /// How the well's colors go together: blended into one fill a person
    /// shapes, one color or a gradient whose colors and direction are theirs,
    /// or apart, a fixed set of separate colors such as the custom app icon's
    /// three banners, whose count and order never change.
    struct Arrangement: Equatable, Sendable {
        static let blended = Arrangement(keepsColorsApart: false)
        static let separate = Arrangement(keepsColorsApart: true)

        /// Whether the colors stand apart: the well shows each as its own
        /// band, top to bottom, and names each one, and the popover leaves
        /// out minus, plus and the gradient's direction.
        let keepsColorsApart: Bool
    }

    // MARK: - Variables

    let title: LocalizedStringResource
    @Binding var fill: CrestColorFill
    /// How strongly grain lies over the colors, which the popover sets too;
    /// nil for a well without texture.
    var texture: Binding<Double>? = nil
    var diameter: CGFloat = 30
    var arrangement = Arrangement.blended
    /// What the colors make, which the popover shows above its wheel as they
    /// change, for colors that make something the popover would otherwise
    /// cover, such as the custom app icon; nil for none.
    var preview: ((CrestColorFill) -> Image)? = nil

    @State private var isOpen = false
    /// The edge of the well the popover's arrow sits on, which the platform
    /// chooses: below the well on the Mac, above or below as there is room on
    /// a phone or iPad.
    @State private var arrowEdge: Edge? = .bottom

    // MARK: - Actions - Drawing

    var body: some View {
        CrestSelectableCard(isSelected: isOpen, accessibilityLabel: Text(title), density: .swatch, tint: nil) {
            isOpen.toggle()
        } content: {
            face
                .overlay { Circle().strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
                .frame(width: diameter, height: diameter)
        }
        .crestPopover(isPresented: $isOpen, arrowEdge: arrowEdge) {
            // A phone keeps the picker at the well rather than on a sheet of
            // its own, which would leave it a small card on an empty page.
            CrestColorPopover(fill: $fill, texture: texture, arrangement: arrangement, preview: preview)
                .presentationCompactAdaptation(.popover)
        }
        .modifier(CrestPlatformColorWellPlacement(arrowEdge: $arrowEdge))
        .accessibilityValue(spokenValue)
        .help(Text(title))
    }

    /// The fill as one, or each color as its own band, top to bottom.
    @ViewBuilder private var face: some View {
        if arrangement.keepsColorsApart {
            VStack(spacing: 0) {
                ForEach(Array(fill.colors.enumerated()), id: \.offset) { _, color in
                    Rectangle().fill(color.color)
                }
            }
            .clipShape(Circle())
        } else {
            Circle().fill(fill.style)
        }
    }

    /// What the well wears, as VoiceOver says it: a color or a gradient, or
    /// each color by name where they stand apart.
    private var spokenValue: Text {
        guard arrangement.keepsColorsApart else { return Text(fill.isGradient ? "Gradient" : "Color") }
        return Text(fill.colors.map { String(localized: CrestColorPopover.name(of: $0)) }.formatted(.list(type: .and)))
    }
}

#if DEBUG
    #Preview("Color wells") {
        @Previewable @State var background = CrestColorFill([.indigo, .sky], kind: .linear, degrees: 90)
        @Previewable @State var accent = CrestColorFill(.sand)
        @Previewable @State var banners = CrestColorFill([.sand, .indigo, .sky])
        HStack(spacing: 24) {
            CrestColorWell(title: "Color", fill: $background)
            CrestColorWell(title: "Accent", fill: $accent)
            CrestColorWell(title: "Colors", fill: $banners, arrangement: .separate)
        }
        .padding(40)
    }
#endif
