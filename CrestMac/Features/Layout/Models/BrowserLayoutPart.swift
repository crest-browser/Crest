import SwiftUI

/// What a piece is to the person who places it: a kind of piece, or for a
/// button the command it runs, which says what the button is called, draws
/// and does. A button whose command a later Crest added goes by its kind.
struct BrowserLayoutPart: Hashable {
    // MARK: - Static Variables

    /// The actions the editor offers a button for, in the order its tray
    /// shows them.
    static let actions: [BrowserLayoutPart] = [
        BrowserCommand.back, .forward, .reloadOrStop, .toggleSidebar, .showSiteControls, .copyPageLink, .sharePage,
        .newTab, .toggleLibrary, .showArchive, .showHistory, .showDownloads, .showSpaces, .listExtensions,
    ].map { BrowserLayoutPart($0) }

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

    /// Whether a row's More menu has something to do for the part once the
    /// row folds it away.
    var offersMenuRow: Bool {
        kind == .actions ? command?.button?.view.worksFromMenu == true : kind.role.offersMenuRow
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

    // MARK: - Actions - Reading

    /// The actions the editor offers that `search` finds by name or by what
    /// they do, every one while it is empty.
    static func actions(matching search: String) -> [BrowserLayoutPart] {
        let search = search.trimmingCharacters(in: .whitespaces)
        return actions.filter { part in
            search.isEmpty || String(localized: part.title).localizedStandardContains(search)
                || String(localized: part.summary).localizedStandardContains(search)
        }
    }

    // MARK: - Actions - Making

    /// A new piece of this part with no size yet, a size no place allows, so
    /// wherever it lands it starts at that place's standard size.
    func unsized(id: UUID, cellID: UUID = UUID()) -> LayoutPiece {
        LayoutPiece(
            id: id, kind: kind, units: 0, grows: false, breadth: 0, weight: 1, holds: nil, lead: 0, startsLine: false,
            hidesTitle: false, keepsRoom: false, limitsPins: false, iconSize: nil,
            actions: command.map { LayoutActions(cells: [LayoutActionCell(id: cellID, command: $0, hides: false)]) })
    }
}

extension LayoutPiece {
    /// What the piece is to the person who placed it.
    var part: BrowserLayoutPart {
        actions?.cells.first?.command.map { BrowserLayoutPart($0) } ?? BrowserLayoutPart(kind)
    }
}

extension LayoutHeldButton {
    /// What the button is to the person who placed it.
    var part: BrowserLayoutPart { BrowserLayoutPart(command) }
}
