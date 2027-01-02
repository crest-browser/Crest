import SwiftUI

extension View {
    /// Registers this row as the source of the system's navigation zoom.
    ///
    /// Only that. The matched-geometry end of a promotion is the shared row's to
    /// decide — `BrowserInteractionCapabilities.usesMatchedGeometryPromotionDestination`
    /// — and this seam supplying it too is what gave one identity two anchors on
    /// the placements that have no native zoom.
    ///
    /// The zoom moves a picture cut to the source's bounds, so what a row draws
    /// past its own, such as a selected tab's glow, has its room in `outset`.
    /// The row keeps its place.
    ///
    /// The page lands as a card with `cornerRadius`, which is how round the
    /// source is with its outset. A source much wider than the page is only
    /// faded into, so a row has no need of it.
    @ViewBuilder
    func mobileTabTransitionSource(
        id: String,
        in namespace: Namespace.ID?,
        usesNativeNavigationTransition: Bool,
        isEnabled: Bool,
        outset: CGFloat = 0,
        cornerRadius: CGFloat = 0
    ) -> some View {
        if let namespace, isEnabled, usesNativeNavigationTransition {
            padding(outset)
                .matchedTransitionSource(id: id, in: namespace) { source in
                    source.clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
                }
                .padding(-outset)
        } else {
            self
        }
    }
}
