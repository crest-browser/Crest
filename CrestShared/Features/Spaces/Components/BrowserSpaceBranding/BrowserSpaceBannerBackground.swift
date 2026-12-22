import SwiftUI

struct BrowserSpaceBannerBackground: View {
    let branding: SpaceBranding

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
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
                .opacity(fieldOpacity)

                // The readability fade darkens the colors under light text and
                // lightens them under dark text.
                if readabilityOpacity > 0 {
                    (branding.foregroundTone(over: colorScheme) == .dark ? Color.white : Color.black)
                        .opacity(readabilityOpacity)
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

    private var fieldOpacity: Double {
        Self.fieldOpacity(branding, reduceTransparency: reduceTransparency)
    }

    private var readabilityOpacity: Double {
        Self.readabilityOpacity(
            branding, reduceTransparency: reduceTransparency, contrast: contrast)
    }

    /// Palette samples under the same base and readability layers as the banner.
    static func colorSamples(branding: SpaceBranding, environment: EnvironmentValues) -> [BrandColor] {
        let resolved = CrestColor.windowBackground.resolve(in: environment)
        let base = BrandColor(
            clampingRed: Double(resolved.red), green: Double(resolved.green), blue: Double(resolved.blue), alpha: 1)
        let reduceTransparency = environment.accessibilityReduceTransparency
        let strength = fieldOpacity(branding, reduceTransparency: reduceTransparency)
        let fade = readabilityOpacity(
            branding, reduceTransparency: reduceTransparency, contrast: environment.colorSchemeContrast)
        let ink = branding.foregroundTone(over: environment.colorScheme) == .dark ? 1.0 : 0.0
        let overlay = BrandColor(red: ink, green: ink, blue: ink)
        let colors = branding.paintedColors
        return (colors.isEmpty ? [SpaceBranding.fallbackColor] : colors).map {
            overlay.composited(opacity: fade, over: $0.composited(opacity: strength, over: base))
        }
    }

    private static func fieldOpacity(_ branding: SpaceBranding, reduceTransparency: Bool) -> Double {
        reduceTransparency ? max(branding.bannerStrength, 0.85) : branding.bannerStrength
    }

    private static func readabilityOpacity(
        _ branding: SpaceBranding, reduceTransparency: Bool, contrast: ColorSchemeContrast
    ) -> Double {
        let configured = reduceTransparency ? max(branding.readabilityFade, 0.42) : branding.readabilityFade
        return min(configured * 0.55 + (contrast == .increased ? 0.1 : 0), 0.7)
    }
}

#if DEBUG
    #Preview("Banner and gradient") {
        HStack(spacing: 16) {
            BrowserSpaceBannerBackground(branding: BrowserSpaceBrandingPreviewFixture.bannerBranding)
            BrowserSpaceBannerBackground(branding: BrowserSpaceBrandingPreviewFixture.gradientBranding)
        }.frame(width: 500, height: 360).padding()
    }
#endif
