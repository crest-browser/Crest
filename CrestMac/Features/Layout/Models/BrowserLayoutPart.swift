import SwiftUI

/// What a piece is to the person who places it: a kind of piece, or for a
/// button the command it runs, which says what the button is called, draws
/// and does. A button whose command a later Crest added goes by its kind.
struct BrowserLayoutPart: Hashable {
    // MARK: - Variables

    let kind: LayoutPieceKind
    /// The command a button runs, or nil for any other piece.
    let command: BrowserCommand?

    var title: LocalizedStringResource {
        guard let command else { return kind.title }
        return command.shortTitle ?? command.title
    }

    var symbol: String { command?.symbol ?? kind.symbol }

    /// What the piece does, in a sentence.
    var summary: LocalizedStringResource { command?.summary ?? kind.summary }

    /// Whether a layout holds the part no more than once. It may hold many
    /// buttons it can't name.
    var standsOnce: Bool {
        !kind.allowsMany && (command != nil || kind != .actions)
    }

    // MARK: - Initializers

    init(_ kind: LayoutPieceKind) {
        self.kind = kind
        command = nil
    }

    init(_ command: BrowserCommand) {
        kind = .actions
        self.command = command
    }

    // MARK: - Actions - Making

    /// A new piece of this part with no size yet, a size no place allows, so
    /// wherever it lands it starts at that place's standard size. A button
    /// that `hides` leaves its row while it can't run.
    func unsized(id: UUID, cellID: UUID = UUID(), hides: Bool = false) -> LayoutPiece {
        LayoutPiece(
            id: id, kind: kind, units: 0, grows: false, breadth: 0, weight: 1, holds: nil, lead: 0, startsLine: false,
            hidesTitle: false, keepsRoom: false, limitsPins: false, iconSize: nil,
            actions: command.map {
                LayoutActions(split: .columns, cells: [LayoutActionCell(id: cellID, command: $0, hides: hides)])
            })
    }
}

extension LayoutPiece {
    /// A button that leaves its row while its command can't run, standing on
    /// its own or held in an address field.
    struct HidingButton: Equatable {
        let id: UUID
        let command: BrowserCommand
    }

    /// What the piece is to the person who placed it.
    var part: BrowserLayoutPart {
        actions?.cells.first?.command.map { BrowserLayoutPart($0) } ?? BrowserLayoutPart(kind)
    }

    /// Whether the piece is a button that leaves its row while its command
    /// can't run.
    var hides: Bool { actions?.cells.first?.hides == true }

    /// The buttons the piece is or holds that leave their row while their
    /// commands can't run.
    var hidingButtons: [HidingButton] {
        let own = hides ? part.command.map { HidingButton(id: id, command: $0) } : nil
        return [own].compactMap(\.self)
            + (holds ?? []).filter(\.hides).map { HidingButton(id: $0.id, command: $0.command) }
    }
}

extension LayoutHeldButton {
    /// What the button is to the person who placed it.
    var part: BrowserLayoutPart { BrowserLayoutPart(command) }
}
