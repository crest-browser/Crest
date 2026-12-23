import SwiftUI

struct BrowserSpaceBannerBackground: View {
    let look: PaintedLook

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var branding: SpaceBranding { look.look }

    var body: some View {
        let opacity = look.paint.bannerOpacity(reducesTransparency: reduceTransparency, contrast: contrast)
        GeometryReader { geometry in
            ZStack {
                CrestColor.windowBackground
                BrowserSpaceThemeField(
                    themeMode: branding.themeMode,
                    bannerPattern: branding.bannerPattern,
                    sidebarFill: resolvedFill,
                    fills: resolvedFills,
                    size: geometry.size
                )
                .opacity(opacity.field)

                // The readability fade darkens the colors under light text and
                // lightens them under dark text.
                if opacity.veil > 0 {
                    (look.paint.tone(over: colorScheme).readsLight ? Color.black : Color.white)
                        .opacity(opacity.veil)
                }

                if branding.textureStrength > 0 {
                    CrestTextureGrain(reducesTransparency: reduceTransparency)
                        .opacity(branding.textureStrength * CrestGrainMetrics.fullOpacity)
                }
            }
            .clipped()
            .drawingGroup(opaque: true)
        }
        .accessibilityHidden(true)
    }

    /// The sidebar's colors as its gradient runs them.
    private var resolvedFill: CrestColorFill {
        CrestColorFill(
            branding.colors.isEmpty ? [SpaceBranding.fallbackColor] : Array(branding.colors),
            kind: CrestGradientKind(branding.gradientKind), degrees: branding.gradientAngle)
    }

    /// The palette's colors as a banner fills them, each running into its
    /// own gradient where it has one.
    private var resolvedFills: [AnyShapeStyle] {
        branding.colors.isEmpty
            ? [AnyShapeStyle(SpaceBranding.fallbackColor.color)]
            : branding.colors.indices.map { branding.slotFill($0).style }
    }

    /// Palette samples under the same base and readability layers as the banner.
    static func colorSamples(of paint: SpacePaint, environment: EnvironmentValues) -> [BrandColor] {
        let resolved = CrestColor.windowBackground.resolve(in: environment)
        let base = BrandColor(
            clampingRed: Double(resolved.red), green: Double(resolved.green), blue: Double(resolved.blue), alpha: 1)
        let opacity = paint.bannerOpacity(
            reducesTransparency: environment.accessibilityReduceTransparency, contrast: environment.colorSchemeContrast)
        let ink = paint.tone(over: environment.colorScheme).readsLight ? 0.0 : 1.0
        let overlay = BrandColor(red: ink, green: ink, blue: ink)
        return paint.sidebarColors.map {
            overlay.composited(opacity: opacity.veil, over: $0.composited(opacity: opacity.field, over: base))
        }
    }
}

#if DEBUG
    #Preview("Banner and gradient") {
        HStack(spacing: 16) {
            BrowserSpaceBannerBackground(look: BrowserSpaceBrandingPreviewFixture.bannerBranding.painted)
            BrowserSpaceBannerBackground(look: BrowserSpaceBrandingPreviewFixture.gradientBranding.painted)
        }.frame(width: 500, height: 360).padding()
    }
#endif
