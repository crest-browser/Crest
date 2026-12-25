import SwiftUI

/// The button at the picked piece's corner that takes it out of the layout.
/// Nothing shows it on a piece every layout keeps.
struct MobileLayoutRemoveBadge: View {
    // MARK: - Static Variables

    private static let diameter: CGFloat = 24

    // MARK: - Variables

    let session: MobileLayoutEditorSession
    let ground: MobileLayoutGround

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.spaceChromeAccent) private var spaceAccent

    // MARK: - Actions - Drawing

    var body: some View {
        if session.carried == nil, let place = session.picked, !place.piece.kind.isRequiredByTouch,
            let frame = ground.frame(among: session.pickedFrames, along: place.edge)
        {
            let corner = corner(of: frame)
            badge(of: place.piece)
                .position(corner)
                .animation(CrestMotion.dragReorder.unlessReducingMotion(reduceMotion), value: frame)
                .transition(
                    .scale(scale: CrestMotion.entranceScale, anchor: ground.anchor(at: corner)).combined(with: .opacity)
                )
                .id(place.piece.id)
        }
    }

    private func badge(of piece: LayoutPiece) -> some View {
        let accent = spaceAccent ?? CrestBrandTheme.accent
        return Button {
            session.remove(piece.id)
        } label: {
            Image(systemName: "minus")
                .font(CrestTypography.compactControlGlyph)
                .foregroundStyle(accent.perceptualForeground(in: colorScheme))
                .frame(width: Self.diameter, height: Self.diameter)
                .background(accent, in: .circle)
                .frame(width: CrestLayout.touchHitTarget, height: CrestLayout.touchHitTarget)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Remove \(String(localized: MobileLayoutPieceSummary(piece).title))"))
    }

    /// The piece's top trailing corner, kept where all a finger can press
    /// shows: the system takes a touch at the very edge of the display.
    private func corner(of frame: CGRect) -> CGPoint {
        let (radius, reach) = (Self.diameter / 2, CrestLayout.touchHitTarget / 2)
        return CGPoint(
            x: min(max(frame.maxX - radius / 2, reach), ground.size.width - reach),
            y: min(max(frame.minY + radius / 2, reach), ground.size.height - reach))
    }
}
