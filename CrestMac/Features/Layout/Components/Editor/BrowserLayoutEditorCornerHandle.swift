import AppKit
import SwiftUI

/// The joint at a corner's inner tip, where a side and a bar meet, drawn
/// like the editor's grips. Dragged along the bar, it gives the corner to
/// the bar; along the side, to the side; out toward the window's corner, a
/// corner of its own. While it is dragged it shows who it would give the
/// corner to. Clicked, it offers all three. While a piece is dragged, it is
/// where the piece goes into the corner, which then stands on its own.
struct BrowserLayoutEditorCornerHandle: View {
    // MARK: - Static Variables

    /// The joint's diameter at rest.
    static let size: CGFloat = 14
    /// How far round the joint the pointer finds it.
    private static let reach: CGFloat = 28
    /// How far the joint is dragged before the corner changes hands.
    private static let decidingDistance: CGFloat = 12
    /// How far a drag out toward the window's corner slants, as the share
    /// of its longer leg its shorter one is, to give the corner itself.
    private static let slant: CGFloat = 0.5

    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let corner: LayoutCorner
    let owner: LayoutCornerOwner
    let give: (LayoutCornerOwner) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false
    /// Who the joint, while it is dragged, would give the corner to.
    @State private var pending: LayoutCornerOwner?

    /// Whether the dragged piece would land in the corner, which a piece
    /// dropped on it makes one of its own.
    private var isTargeted: Bool {
        guard let status = session.status, !status.isRefused, case .corner(corner, _) = status.target else {
            return false
        }
        return session.shown?.corners.contains { $0.corner == corner && $0.owner.holdsPieces } == false
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let isTargeted = isTargeted
        let isOpen = isTargeted || isHovering || pending != nil
        ZStack {
            Circle()
                .fill(isTargeted ? CrestColor.selection : CrestColor.hover)
                .overlay {
                    Circle().strokeBorder(
                        isOpen ? CrestColor.selectedBorder : CrestColor.subtleBorder, lineWidth: CrestLayout.hairline)
                }
            if isOpen {
                Image(systemName: isTargeted ? "plus" : (pending ?? owner).symbol)
                    .font(.system(size: 9, weight: .semibold))
                    .scaleEffect(x: isTargeted ? 1 : mirror.x, y: isTargeted ? 1 : mirror.y)
                    .foregroundStyle(.primary)
                    .transition(.opacity)
            }
        }
        .frame(width: Self.size, height: Self.size)
        .scaleEffect(isOpen ? 1.6 : 1)
        .frame(width: Self.reach, height: Self.reach)
        .contentShape(Circle())
        .overlay {
            BrowserLayoutEditorPointerInput(
                cursor: .openHand, dragDistance: Self.decidingDistance,
                hover: { isHovering = $0 },
                drag: { pending = choice(for: $0) },
                dragEnd: { translation in
                    pending = nil
                    give(choice(for: translation))
                },
                click: { showMenu(from: $0) }
            )
        }
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: isOpen)
        .help(Text("Drag along the bar or the sidebar to give it this corner, or outward to make it its own"))
        .accessibilityElement()
        .accessibilityLabel(Text("Corner"))
        .accessibilityValue(Text(title(of: owner)))
        .accessibilityActions {
            ForEach(LayoutCornerOwner.all, id: \.tag) { choice in
                Button(title(of: choice)) { give(choice) }
            }
        }
    }

    // MARK: - Actions - Dragging

    /// Who a drag of `translation` gives the corner to: along the bar, the
    /// bar; along the side, the side; out toward the window's corner,
    /// slanting between the two, the corner itself.
    private func choice(for translation: CGSize) -> LayoutCornerOwner {
        let across = abs(translation.width)
        let down = abs(translation.height)
        let outward = translation.width * mirror.x < 0 && translation.height * mirror.y < 0
        if outward, min(across, down) > Self.slant * max(across, down) { return .own }
        return across > down ? .bar : .side
    }

    // MARK: - Actions - Menu

    /// The owners the corner can go to, each named for the edge it is, the
    /// current one checked.
    private func showMenu(from view: NSView) {
        let menu = NSMenu(title: String(localized: "Corner"))
        menu.autoenablesItems = false
        for choice in LayoutCornerOwner.all {
            let give = give
            menu.addItem(
                .layoutEditorItem(
                    title(of: choice), symbol: choice.symbol,
                    isOn: choice == owner, image: image(of: choice)
                ) { give(choice) })
        }
        let below = corner.bar == .top
        menu.popUp(
            positioning: nil, at: CGPoint(x: view.bounds.midX, y: below ? view.bounds.minY : view.bounds.maxY),
            in: view)
    }

    /// `owner`'s symbol turned to face this corner.
    private func image(of owner: LayoutCornerOwner) -> NSImage? {
        guard let symbol = NSImage(systemSymbolName: owner.symbol, accessibilityDescription: nil) else { return nil }
        let mirror = mirror
        guard mirror.x < 0 || mirror.y < 0 else { return symbol }
        let image = NSImage(size: symbol.size, flipped: false) { rect in
            let transform = NSAffineTransform()
            transform.translateX(by: mirror.x < 0 ? rect.width : 0, yBy: mirror.y < 0 ? rect.height : 0)
            transform.scaleX(by: mirror.x, yBy: mirror.y)
            transform.concat()
            symbol.draw(in: rect)
            return true
        }
        image.isTemplate = true
        return image
    }

    /// What `owner` is called at this corner: the side's and the bar's own
    /// names, or a corner of its own.
    private func title(of owner: LayoutCornerOwner) -> String {
        if owner == .side { return String(localized: corner.side.title) }
        if owner == .bar { return String(localized: corner.bar.title) }
        return String(localized: owner.title)
    }

    /// The owner's symbol turned to face this corner: they are drawn for
    /// the top leading one.
    private var mirror: (x: CGFloat, y: CGFloat) {
        (corner.side == .leading ? 1 : -1, corner.bar == .top ? 1 : -1)
    }
}
