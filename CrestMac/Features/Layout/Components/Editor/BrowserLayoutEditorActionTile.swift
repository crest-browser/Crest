import SwiftUI

/// One action in the editor's tray: its icon on a plate as large as the
/// button it makes, and its name under it. Dragged out, it becomes a button
/// where it lands; clicked, it goes where it first fits. One the layout
/// already holds has a check, and a click picks its button.
struct BrowserLayoutEditorActionTile: View {
    // MARK: - Static Variables

    /// How large the icon draws.
    private static let symbolSize: CGFloat = 15

    // MARK: - Variables

    let offer: LayoutActionOffer
    let session: BrowserLayoutEditorSession
    let editor: BrowserLayoutEditorContext?

    @State private var isHovering = false

    private var part: BrowserLayoutPart { BrowserLayoutPart(offer.command) }
    private var isPlaced: Bool { offer.placedID != nil }

    /// The plate's shape, the canvas's.
    private var plate: RoundedRectangle {
        RoundedRectangle(cornerRadius: BrowserLayoutPlan.plateRadius, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: BrowserLayoutEditorComponentTile.gap) {
            Image(systemName: part.symbol)
                .font(.system(size: Self.symbolSize, weight: .medium))
                .frame(width: BrowserLayoutGrid.standard.span(1), height: BrowserLayoutPlan.fieldHeight)
                .background { plate.fill(isHovering ? CrestColor.hover : CrestColor.chromeSurface) }
                .overlay(alignment: .topTrailing) {
                    if isPlaced {
                        BrowserLayoutEditorBadge(symbol: "checkmark")
                            .offset(x: BrowserLayoutEditorTray.badgeReach, y: -BrowserLayoutEditorTray.badgeReach)
                    }
                }
            // A long name takes a second line, whose room every tile keeps.
            Text(part.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isPlaced ? .secondary : .primary)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, BrowserLayoutEditorTray.badgeReach)
        .contentShape(Rectangle())
        .overlay {
            BrowserLayoutEditorTileGrip(
                part: part, lifts: editor != nil && !isPlaced, session: session, editor: editor,
                click: press, hoverChanged: { isHovering = $0 })
        }
        .animation(CrestMotion.hover, value: isHovering)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(part.title))
        .accessibilityValue(isPlaced ? Text("In the layout") : Text(""))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { press() }
    }

    // MARK: - Actions - Pressing

    /// Picks the button that already runs the action, or else adds one while
    /// the layout takes changes.
    private func press() {
        if let placed = offer.placedID {
            session.pick(placed)
        } else if editor != nil {
            session.add(part)
        }
    }
}
