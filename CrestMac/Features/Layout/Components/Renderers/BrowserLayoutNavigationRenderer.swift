import SwiftUI

/// Back, Forward and Reload as one piece: close together, sharing the
/// piece's columns across a row or a bar, and a cell each down a rail. Each
/// is its command's own button, so it does what the command does wherever
/// it stands.
struct BrowserLayoutNavigationRenderer: BrowserLayoutComponentRenderer {
    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    private var buttons: [LayoutPieceKind] { slot.piece.gathered }

    // MARK: - Actions - Presentation

    var body: some View {
        let stack =
            slot.form.isRail
            ? AnyLayout(VStackLayout(spacing: BrowserLayoutPlan.gutter))
            : AnyLayout(HStackLayout(spacing: BrowserLayoutPlan.gutter))
        stack {
            ForEach(buttons, id: \.tag) { kind in
                BrowserLayoutCommandRenderer(slot: slot.holding(kind.button(id: slot.piece.id), plate: plate(of: kind)))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(slot.piece.kind.title))
    }

    /// The plate `kind`'s button fills: a rail's cell, or an even share of
    /// the piece's columns, once a local page's reload menu has its room
    /// beside Reload.
    private func plate(of kind: LayoutPieceKind) -> CGSize {
        guard !slot.form.isRail else { return slot.plate }
        let menu = buttons.contains(.reload) ? slot.context.reloadMenuWidth : 0
        let gaps = CGFloat(max(0, buttons.count - 1)) * BrowserLayoutPlan.gutter
        let share = max(0, slot.plate.width - gaps - menu) / CGFloat(max(1, buttons.count))
        return CGSize(width: kind == .reload ? share + menu : share, height: slot.plate.height)
    }

    // MARK: - Actions - Outside a Piece

    /// A switch for each button the piece may hold, the last of which stays.
    static func settings(_ editing: BrowserLayoutPieceSettings) -> some View {
        let buttons = editing.piece.gathered
        return BrowserLayoutSettingsSection(title: "Buttons") {
            ForEach(editing.piece.kind.gathers, id: \.tag) { kind in
                Toggle(
                    isOn: Binding(
                        get: { buttons.contains(kind) },
                        set: { editing.session.setGathers(kind, in: editing.piece, $0) })
                ) {
                    Label {
                        Text(kind.title)
                    } icon: {
                        Image(systemName: kind.symbol)
                            .frame(width: 16)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch)
                .disabled(buttons == [kind])
            }
        }
    }

    /// Each button's command, run from the menu as the button runs it.
    static func foldedItem(_ folded: BrowserLayoutFoldedPiece) -> some View {
        ForEach(folded.piece.gathered, id: \.tag) { kind in
            BrowserLayoutCommandRenderer.foldedItem(
                BrowserLayoutFoldedPiece(
                    piece: kind.button(id: folded.piece.id), context: folded.context, commands: folded.commands))
        }
    }

    /// A dot for each of its buttons.
    static func rowMark() -> some View {
        HStack(spacing: 2) {
            ForEach(LayoutPieceKind.navigation.gathers, id: \.tag) { _ in
                BrowserLayoutDiagramDot()
            }
        }
    }
}
