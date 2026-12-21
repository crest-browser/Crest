//
//  BrowserLayoutRowOverflow.swift
//  CrestMac
//

import SwiftUI

/// The More button at the end of a row too narrow for all its pieces, whose
/// menu does what the folded pieces do. A piece with nothing to do from a
/// menu, such as a title or a spacer, folds away without a row of its own,
/// and the button shows only while a folded piece has a row. Pinned
/// extensions stay in Site Controls, which never folds.
struct BrowserLayoutRowOverflow: View {
    // MARK: - Variables

    /// The pieces the row folded, in the row's order.
    let folded: [LayoutPiece]
    let context: BrowserLayoutPieceContext

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.browserWindowCommands) private var windowCommands
    @Environment(\.browserLayoutGrid) private var grid

    /// The folded pieces the menu has a row for.
    private var acting: [LayoutPiece] {
        folded.filter(\.kind.offersMenuRow)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        Menu {
            Group {
                ForEach(acting) { piece in
                    item(for: piece.kind)
                }
            }
            .crestMenuActionLabelStyle()
        } label: {
            Label("More", systemImage: "ellipsis")
                .labelStyle(.iconOnly)
                .frame(width: grid.column, height: BrowserLayoutGrid.plateHeight)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(Text("More"))
        .accessibilityIdentifier("browser-layout-row-overflow")
        // The button stays mounted while nothing folds, so the row knows its
        // width before the first piece folds.
        .opacity(acting.isEmpty ? 0 : 1)
        .allowsHitTesting(!acting.isEmpty)
        .accessibilityHidden(acting.isEmpty)
    }

    // MARK: - Actions - Items

    /// What the menu does for a folded piece of `kind`, as its component
    /// says: a button runs its command, the field opens the palette, and the
    /// Space's pins and the ways between Spaces list what they hold.
    private func item(for kind: LayoutPieceKind) -> some View {
        BrowserLayoutComponentRegistry(
            kind,
            .foldedItem(
                BrowserLayoutFoldedPiece(
                    kind: kind, context: context, commands: windowCommands, reduceMotion: reduceMotion)))
    }
}
