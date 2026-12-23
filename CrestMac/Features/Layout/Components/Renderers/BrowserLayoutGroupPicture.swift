import SwiftUI

/// A group drawn large in the editor's settings column: each of its buttons
/// over its part of the room they share. A click picks one, and one dragged
/// onto another takes its place, the others moving along.
struct BrowserLayoutGroupPicture: View {
    // MARK: - Types

    /// The button being dragged, how far, and the place it would take.
    private struct Drag: Equatable {
        let id: UUID
        var translation: CGSize
        var index: Int?
    }

    // MARK: - Static Variables

    private static let size = CGSize(width: 200, height: 112)
    private static let gap = CrestSpacing.extraSmall
    private static let symbolSize: CGFloat = 17
    /// The ring round the picked button, as the canvas rings a picked piece.
    private static let ringWidth: CGFloat = 2
    /// How far a press moves before it carries a button.
    private static let liftDistance: CGFloat = 3

    // MARK: - Variables

    let buttons: [LayoutPiece]
    /// Where each button stands in the group, as parts of its width and
    /// height.
    let frames: [CGRect]
    let picked: UUID
    let pick: (UUID) -> Void
    let reorder: (UUID, Int) -> Void
    /// Hands over what puts the carried button back, or nothing once none is
    /// carried.
    let carries: ((() -> Void)?) -> Void

    @State private var drag: Drag?
    /// Whether the button was put back while the pointer still holds it, which
    /// then moves nothing until it lets go.
    @State private var isPutBack = false
    @Namespace private var picture
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Actions - Presentation

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(zip(buttons, frames).enumerated()), id: \.element.0.id) { index, cell in
                button(cell.0, at: index, in: frame(of: cell.1))
            }
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .coordinateSpace(.named(picture))
        .frame(maxWidth: .infinity)
        .animation(CrestMotion.dragReorder.unlessReducingMotion(reduceMotion), value: buttons.map(\.id))
        .animation(CrestMotion.dragReorder.unlessReducingMotion(reduceMotion), value: frames)
        .onDisappear { if drag != nil { carries(nil) } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Buttons"))
    }

    private func button(_ button: LayoutPiece, at index: Int, in frame: CGRect) -> some View {
        let isCarried = drag?.id == button.id
        return Image(systemName: button.part.symbol)
            .font(.system(size: Self.symbolSize, weight: .medium))
            .frame(width: frame.width, height: frame.height)
            .modifier(BrowserLayoutEditorHidingMark(isOn: button.hides))
            .crestInteractiveSurface(
                isSelected: button.id == picked, isHovering: !isCarried && drag?.index == index,
                cornerRadius: CrestRadius.control, showsRestingSurface: true
            )
            .overlay {
                if button.id == picked {
                    RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous)
                        .strokeBorder(.primary, lineWidth: Self.ringWidth)
                }
            }
            .contentShape(.rect)
            .offset(isCarried ? offset : .zero)
            .gesture(carrying(button))
            .onTapGesture { pick(button.id) }
            .padding(.leading, frame.minX)
            .padding(.top, frame.minY)
            .zIndex(isCarried ? 1 : 0)
            .help(Text(button.part.title))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(button.part.title))
            .accessibilityAddTraits(button.id == picked ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { pick(button.id) }
            .accessibilityActions {
                if index > 0 {
                    Button("Move Earlier") { reorder(button.id, index - 1) }
                }
                if index < buttons.count - 1 {
                    Button("Move Later") { reorder(button.id, index + 1) }
                }
            }
    }

    // MARK: - Actions - Dragging

    private func carrying(_ button: LayoutPiece) -> some Gesture {
        DragGesture(minimumDistance: Self.liftDistance, coordinateSpace: .named(picture))
            .onChanged { value in
                guard !isPutBack else { return }
                if drag == nil { carries(putBack) }
                drag = Drag(id: button.id, translation: value.translation, index: index(at: value.location))
            }
            .onEnded { value in
                guard !isPutBack else {
                    isPutBack = false
                    return
                }
                let index = index(at: value.location)
                drag = nil
                carries(nil)
                pick(button.id)
                guard let index, buttons.firstIndex(where: { $0.id == button.id }) != index else { return }
                reorder(button.id, index)
            }
    }

    private func putBack() {
        isPutBack = true
        withAnimation(CrestMotion.dragReorder.unlessReducingMotion(reduceMotion)) { drag = nil }
    }

    /// The button whose part of the group `point` is over. The parts count
    /// from the group's leading edge, and the pointer from its left one.
    private func index(at point: CGPoint) -> Int? {
        let point = point.mirrored(in: Self.size.width, reading: direction)
        return frames.firstIndex { frame(of: $0).contains(point) }
    }

    // MARK: - Actions - Measuring

    /// How far the carried button stands from its place. An offset counts from
    /// the leading edge, and the pointer's travel from the left one.
    private var offset: CGSize {
        let travel = drag?.translation ?? .zero
        return direction == .rightToLeft ? CGSize(width: -travel.width, height: travel.height) : travel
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
