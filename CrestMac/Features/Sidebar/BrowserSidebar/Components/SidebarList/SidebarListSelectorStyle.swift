import SwiftUI

/// What the moving selection wears round its surface, which Core Animation
/// draws: its edge, its shadow and its glow, each as a selected row's own
/// surface draws it.
struct SidebarListSelectorStyle: Equatable {
    // MARK: - Types

    struct Halo: Equatable {
        let color: Color.Resolved
        let radius: CGFloat
        let yOffset: CGFloat
    }

    // MARK: - Variables

    let edge: Color.Resolved
    let edgeWidth: CGFloat
    /// Nil where transparency is reduced.
    let shadow: Halo?
    /// Nil where the person chose no glow, or transparency is reduced.
    let glow: Halo?

    // MARK: - Initializers

    /// The style of a selected row in `context`'s Space. Reading it observes
    /// the choices it is made from.
    @MainActor
    init(context: BrowserSidebarListContext, environment: EnvironmentValues) {
        let appearance = BrowserDeviceAppearanceStore.shared.tabs
        let style = appearance.selectedTabStyle
        let accent = Self.accent(of: context, presentation: environment.sidebarSpacePresentation)
        let materialScheme = CrestSurfaceTone.shownScheme(
            over: environment.colorScheme, window: environment.deviceColorScheme)
        edge = BrowserTabAppearanceSurface.selectedRowEdge(
            appearance: appearance, style: style, accent: accent, showsBorder: appearance.borders == .all,
            materialScheme: materialScheme, contrast: environment.colorSchemeContrast
        ).resolve(in: environment)
        edgeWidth =
            environment.colorSchemeContrast == .increased
            ? CrestInteractiveSurfaceMetrics.increasedContrastBorderWidth : 1
        guard !environment.accessibilityReduceTransparency else {
            shadow = nil
            glow = nil
            return
        }
        shadow =
            if style.liesOnPaper {
                Halo(
                    color: CrestBrandPalette.ink.opacity(CrestOpacity.paperShadow * appearance.selectedTabOpacity)
                        .resolve(in: environment),
                    radius: CrestInteractiveSurfaceMetrics.paperShadowRadius,
                    yOffset: CrestInteractiveSurfaceMetrics.paperShadowYOffset)
            } else {
                Halo(
                    color: Color.black.opacity(CrestOpacity.interactionSelectionShadow).resolve(in: environment),
                    radius: CrestInteractiveSurfaceMetrics.selectedShadowRadius,
                    yOffset: CrestInteractiveSurfaceMetrics.selectedShadowYOffset)
            }
        let glowStrength = BrowserTabAppearance.intensity(appearance.pinGlow) * BrowserTabSelectionGlow.strength
        glow =
            glowStrength > 0
            ? Halo(
                color: accent.opacity(glowStrength).resolve(in: environment),
                radius: BrowserTabSelectionGlow.blurRadius,
                yOffset: 0) : nil
    }

    // MARK: - Actions - Drawing

    /// The accent a row in `context`'s Space draws its selection with.
    @MainActor
    static func accent(of context: BrowserSidebarListContext, presentation: SidebarSpacePresentation?) -> Color {
        let branding = presentation?.branding ?? context.space.settings.look
        return (BrowserDeviceAppearanceStore.shared.tabs.color ?? branding.primaryColor).color
    }
}

/// The surface the moving selection clips to its own shape: the selected
/// row's, with no corners, edge or shadow of its own in view.
struct SidebarListSelectorGround: View {
    // MARK: - Variables

    let context: BrowserSidebarListContext

    @Environment(\.sidebarSpacePresentation) private var spacePresentation

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .modifier(
                BrowserTabAppearanceSurface(
                    appearance: BrowserDeviceAppearanceStore.shared.tabs,
                    accent: SidebarListSelectorStyle.accent(of: context, presentation: spacePresentation),
                    isPinned: false, isSelected: true, isHovering: false, cornerRadius: 0)
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
