import SwiftUI

/// A group's buttons in the room they share, each where the core places it.
/// The group only holds them together and draws nothing of its own: each
/// button is the one that stands alone elsewhere, on its own plate over its
/// own cell, and lights, presses and dims by itself. Presses meet between two
/// buttons and reach the edges of the band the group stands in, so the
/// pointer is always on one of them. As one leaves its row the others fill
/// the group, which keeps its size. In the editor a button set to hide wears
/// its mark, all of them draw smaller where a crowded row narrows the group,
/// and one being carried leaves a gap.
struct BrowserLayoutActionGroup: View {
    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    @Environment(\.browserLayoutCarried) private var carried
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isInEditor: Bool { slot.context.isInEditor }

    // MARK: - Actions - Presentation

    var body: some View {
        let buttons = slot.buttons
        let scale = scale(of: buttons)
        ZStack(alignment: .topLeading) {
            ForEach(buttons, id: \.button.id) { button, place in
                BrowserLayoutCommandRenderer(slot: slot.holding(button, at: place))
                    .modifier(
                        BrowserLayoutEditorButtonFit(
                            size: place.frame.rect.size, hides: isInEditor && button.hides, scale: scale)
                    )
                    .opacity(carried.contains(button.id) ? 0 : 1)
                    .transition(entrance)
                    .padding(.leading, place.frame.x)
                    .padding(.top, place.frame.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(slot.piece.title))
    }

    /// How a button comes into the group and leaves it.
    private var entrance: AnyTransition {
        reduceMotion ? .opacity : .scale(scale: CrestMotion.entranceScale).combined(with: .opacity)
    }

    // MARK: - Actions - Measuring

    /// How much smaller `buttons` draw, all alike: as the one with the least
    /// room for what it draws must, in the editor, and no smaller in a window.
    private func scale(of buttons: [(button: LayoutPiece, place: LayoutActionPlace)]) -> CGFloat {
        guard isInEditor else { return 1 }
        return buttons.map { BrowserLayoutEditorButtonFit.scale(of: $0.place.frame.rect.size, hides: $0.button.hides) }
            .min() ?? 1
    }
}
