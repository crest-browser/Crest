import SwiftUI

/// The outline a collapsed folder's row wears while releasing would move the
/// lifted folder into it. An open tab's row shows the parts of a drop on it
/// instead; see `BrowserSidebarTabDropZones`.
///
/// Whether that is what release means is resolved by
/// `BrowserSidebarReorderState` from the measured geometry, so this view reads
/// the answer rather than re-deriving it from a drag session. It reads it
/// itself, so only the outline redraws as a lift's target moves, never the
/// row it decorates.
struct BrowserFolderNestDropHighlight: View {
    // MARK: - Types

    /// The outline itself: the drop indicator's colour around a faint fill
    /// of it, which a folder's chip in a bar wears too.
    struct Outline: View {
        /// How strongly the outline's inside wears the drop indicator's color.
        private static let fillOpacity = 0.14

        let cornerRadius: CGFloat

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            shape
                .fill(CrestColor.dropIndicator.opacity(Self.fillOpacity))
                .overlay { shape.strokeBorder(CrestColor.dropIndicator, lineWidth: 1.5) }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// What the outline marks.
    enum Target: Equatable {
        case folder(UUID)

        /// Whether releasing the lift `state` holds would file it inside the
        /// row this marks.
        @MainActor
        func isTargeted(in state: BrowserSidebarReorderState) -> Bool {
            switch self {
            case .folder(let folderID):
                state.isTargetedFolder(folderID)
                    && (state.lift?.item.showsFolderNestOutline ?? false)
            }
        }
    }

    let state: BrowserSidebarReorderState
    let target: Target
    /// How many folders hold the row this marks, whose bounds start at the
    /// sidebar's leading edge however deep the row is; the outline steps in
    /// and tightens to match the surface drawn there.
    var depth = 0

    var body: some View {
        if target.isTargeted(in: state) {
            Outline(cornerRadius: BrowserSidebarMetrics.layerCornerRadius(depth: depth))
                .padding(.leading, BrowserFolderLayout.surfaceLeadingInset(depth: depth))
                .padding(.trailing, BrowserSidebarMetrics.layerInset)
        }
    }
}
