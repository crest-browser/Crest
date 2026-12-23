import SwiftUI

/// A group drawn large in the editor's settings column: each of its buttons
/// over its part of the room they share. A click picks one, and one dragged
/// goes where the pointer is among the others, which open the spot for it as
/// they do on the canvas.
struct BrowserLayoutGroupPicture: View {
    // MARK: - Types

    /// The button being dragged, how far, where it would go, and the group
    /// with it there.
    private struct Drag: Equatable {
        let id: UUID
        var translation: CGSize = .zero
        var target: LayoutTarget?
        var group: LayoutPiece?
    }

    /// A button of the group, and where it stands in the picture.
    private struct Spot: Identifiable {
        let button: LayoutPiece
        let index: Int
        let frame: CGRect

        var id: UUID { button.id }
    }

    // MARK: - Static Variables

    private static let size = CGSize(width: 200, height: 112)
    private static let gap = CrestSpacing.extraSmall
    private static let symbolSize: CGFloat = 17
    /// The ring round the picked button, as the canvas rings a picked piece.
    private static let ringWidth: CGFloat = 2

    // MARK: - Variables

    let piece: LayoutPiece
    /// The button picked in the group, or nil while the group itself is.
    let picked: UUID?
    let session: BrowserLayoutEditorSession

    @State private var drag: Drag?
    /// Whether the button was put back while the pointer still holds it, which
    /// then moves nothing until it lets go.
    @State private var isPutBack = false
    @Namespace private var picture
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var motion: Animation? { CrestMotion.dragReorder.unlessReducingMotion(reduceMotion) }

    // MARK: - Actions - Presentation

    var body: some View {
        let stood = spots(of: piece)
        let shown = drag?.group.map(spots(of:)) ?? stood
        ZStack(alignment: .topLeading) {
            if let landing = shown.first(where: { $0.id == drag?.id }), drag?.group != nil {
                RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous)
                    .fill(.primary.opacity(CrestOpacity.dropSlot))
                    .frame(width: landing.frame.width, height: landing.frame.height)
                    .offset(x: landing.frame.minX, y: landing.frame.minY)
                    .transition(.opacity)
            }
            ForEach(stood) { spot in
                // The carried one stays under the pointer as the others part.
                button(spot, in: (spot.id == drag?.id ? nil : shown.first { $0.id == spot.id }?.frame) ?? spot.frame)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        // A tooltip opens past them all, as the group's do in the window.
        .modifier(CrestTooltipCrowding(axis: .vertical))
        .coordinateSpace(.named(picture))
        .frame(maxWidth: .infinity)
        .animation(motion, value: piece)
        .animation(motion, value: drag?.group)
        .onDisappear { if drag != nil { session.buttonReleaser = nil } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Buttons"))
    }

    private func button(_ spot: Spot, in frame: CGRect) -> some View {
        let button = spot.button
        let isCarried = drag?.id == button.id
        return Image(systemName: button.part.symbol)
            .font(.system(size: Self.symbolSize, weight: .medium))
            .frame(width: frame.width, height: frame.height)
            .modifier(BrowserLayoutEditorHidingMark(isOn: button.hides))
            .crestInteractiveSurface(
                isSelected: button.id == picked, isHovering: false, cornerRadius: CrestRadius.control,
                showsRestingSurface: true
            )
            .overlay {
                if button.id == picked {
                    RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous)
                        .strokeBorder(.primary, lineWidth: Self.ringWidth)
                }
            }
            .contentShape(.rect)
            .commandHelp(button.part.command, titled: String(localized: button.part.title))
            .offset(isCarried ? offset : .zero)
            .gesture(carrying(button))
            .onTapGesture { session.pick(button.id) }
            .padding(.leading, frame.minX)
            .padding(.top, frame.minY)
            .zIndex(isCarried ? 1 : 0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(button.part.title))
            .accessibilityAddTraits(button.id == picked ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { session.pick(button.id) }
            .accessibilityActions {
                if spot.index > 0 {
                    Button("Move Earlier") { session.reorder(button.id, to: spot.index - 1) }
                }
                if spot.index < piece.buttons.count - 1 {
                    Button("Move Later") { session.reorder(button.id, to: spot.index + 1) }
                }
            }
    }

    // MARK: - Actions - Dragging

    private func carrying(_ button: LayoutPiece) -> some Gesture {
        DragGesture(minimumDistance: BrowserLayoutEditorSession.liftDistance, coordinateSpace: .named(picture))
            .onChanged { value in
                guard !isPutBack else { return }
                if drag == nil { session.buttonReleaser = putBack }
                carry(button, by: value.translation, to: value.location)
            }
            .onEnded { value in
                guard !isPutBack else {
                    isPutBack = false
                    return
                }
                carry(button, by: value.translation, to: value.location)
                let target = drag?.target
                session.buttonReleaser = nil
                session.pick(button.id)
                withAnimation(motion) {
                    drag = nil
                    if let target { session.move(button.id, to: target) }
                }
            }
    }

    /// Carries `button` as far as `translation`, to `location`, and has the
    /// others open the spot the core gives it there. Outside the picture it
    /// goes back where it was.
    private func carry(_ button: LayoutPiece, by translation: CGSize, to location: CGPoint) {
        var drag = drag ?? Drag(id: button.id, target: piece.place(of: button.id), group: piece)
        drag.translation = translation
        // The parts count from the group's leading edge, and the pointer from
        // its left one.
        let point = location.mirrored(in: Self.size.width, reading: direction)
        let room = CGRect(origin: .zero, size: Self.size)
        var target: LayoutTarget?
        if room.contains(point), let carried = piece.standing(button.id, as: UUID()) {
            // There is no beside here: at an end of the picture it stays where
            // it last aimed.
            target =
                LayoutTarget.group(
                    with: piece, for: carried, form: .bar, sharesBar: false, drawnAt: room, at: point,
                    after: drag.target, asking: session.core) ?? drag.target
        }
        if target != drag.target {
            drag.target = target
            drag.group = target.flatMap { session.group(piece, moving: button.id, to: $0) }
        }
        self.drag = drag
    }

    private func putBack() {
        isPutBack = true
        withAnimation(motion) { drag = nil }
    }

    // MARK: - Actions - Measuring

    /// How far the carried button stands from its place. An offset counts from
    /// the leading edge, and the pointer's travel from the left one.
    private var offset: CGSize {
        let travel = drag?.translation ?? .zero
        return direction == .rightToLeft ? CGSize(width: -travel.width, height: travel.height) : travel
    }

    /// The buttons of `group`, each where it stands in the picture.
    private func spots(of group: LayoutPiece) -> [Spot] {
        zip(group.buttons, session.parts(of: group)).enumerated().map { index, part in
            Spot(button: part.0, index: index, frame: frame(of: part.1))
        }
    }

    /// The room `part` of the group takes in the picture, half a gap in from
    /// each of its edges.
    private func frame(of part: CGRect) -> CGRect {
        CGRect(
            x: part.minX * Self.size.width, y: part.minY * Self.size.height, width: part.width * Self.size.width,
            height: part.height * Self.size.height
        )
        .insetBy(dx: Self.gap / 2, dy: Self.gap / 2)
    }
}
