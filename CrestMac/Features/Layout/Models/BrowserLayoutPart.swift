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

    /// What the piece is to the person who placed it, a group by its first
    /// button.
    var part: BrowserLayoutPart {
        actions?.cells.first?.command.map { BrowserLayoutPart($0) } ?? BrowserLayoutPart(kind)
    }

    /// What the piece is called: a group, by each of its buttons in turn.
    var title: LocalizedStringResource {
        guard isGroup else { return part.title }
        let names = buttons.map { String(localized: $0.part.title) }
        // The names are localized already, so the list of them has no words
        // of its own to look up.
        return LocalizedStringResource(stringLiteral: names.formatted(.list(type: .and)))
    }

    /// What the piece does, in a sentence, a group's buttons together. A
    /// button says what its command does, and nothing where the command has
    /// no more to say than its name.
    var summary: LocalizedStringResource? {
        guard let actions, !isGroup else { return kind.summary }
        return actions.cells.first?.command?.summary
    }

    /// Whether the piece is more than one button, sharing its room.
    var isGroup: Bool { (actions?.cells.count ?? 0) > 1 }

    /// The buttons the piece is, each as a piece of its own by the identity a
    /// window finds it by: a plain button's own, and in a group each cell's.
    /// None for any other piece.
    var buttons: [LayoutPiece] {
        guard let actions else { return [] }
        guard isGroup else { return [self] }
        return actions.cells.map { cell in
            (cell.command.map { BrowserLayoutPart($0) } ?? BrowserLayoutPart(kind))
                .unsized(id: cell.id, cellID: cell.id, hides: cell.hides)
        }
    }

    /// Whether the piece is a button that leaves its row while its command
    /// can't run, or a group of nothing else.
    var hides: Bool { actions?.cells.allSatisfy(\.hides) == true }

    /// How many of its row's columns a control takes, a group those its
    /// buttons' arrangement was given; nil for a piece sized in units.
    var controlColumns: Int? {
        kind.controlUnits.map { isGroup ? max($0, units) : $0 }
    }

    /// The buttons the piece is or holds that leave their row while their
    /// commands can't run.
    var hidingButtons: [HidingButton] {
        let own = buttons.filter(\.hides).compactMap { button in
            button.part.command.map { HidingButton(id: button.id, command: $0) }
        }
        return own + (holds ?? []).filter(\.hides).map { HidingButton(id: $0.id, command: $0.command) }
    }

    // MARK: - Actions - Reading

    /// Whether `id` names the piece, or a button it is or holds.
    func includes(_ id: UUID) -> Bool {
        self.id == id || actions?.cells.contains { $0.id == id } == true || holds?.contains { $0.id == id } == true
    }
}

extension LayoutHeldButton {
    /// What the button is to the person who placed it.
    var part: BrowserLayoutPart { BrowserLayoutPart(command) }
}
