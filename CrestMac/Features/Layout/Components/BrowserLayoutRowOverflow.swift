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

    private var model: BrowserRootModel { context.model }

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

    /// What the menu does for a folded piece of `kind`, as its role does:
    /// a button runs its command, the field opens the palette, and the
    /// Space's pins and the ways between Spaces list what they hold.
    @ViewBuilder private func item(for kind: LayoutPieceKind) -> some View {
        let title = String(localized: kind.title)
        switch BrowserLayoutRole(kind.role) {
        case .command:
            if let command = kind.command {
                let action = BrowserLayoutCommandAction(
                    kind: kind, command: BrowserLayoutCommand(command), context: context, commands: windowCommands,
                    reduceMotion: reduceMotion)
                Button(action.title, systemImage: action.symbol, action: action.perform)
                    .disabled(!action.isEnabled)
            }
        case .addressField:
            Button(String(localized: "Open Location"), systemImage: kind.symbol) {
                model.chrome.openLocation(model.address)
            }
        case .pinnedTiles:
            pinnedTabs(title: title, symbol: kind.symbol)
        case .spaceSwitcher, .spaceSelector:
            Menu {
                ForEach(context.sidebar.availableSpaces) { space in
                    Button {
                        context.sidebar.selectSpace(space.id)
                    } label: {
                        BrowserSpaceIdentityLabel(space: space, title: space.settings.name)
                    }
                }
            } label: {
                Label(title, systemImage: kind.symbol)
            }
        case .windowControls, .pinnedCells, .tabList, .widgetDeck, .emptyRoom:
            // The core offers no row for these.
            EmptyView()
        }
    }

    /// The shown Space's pinned tabs, each of which shows its page. A locked
    /// Space's pins are never listed, and a pin chosen after its Space locks
    /// or leaves the window does nothing.
    @ViewBuilder private func pinnedTabs(title: String, symbol: String) -> some View {
        let assignment = model.browser.shownSpace.map(BrowserSpaceRuntimeAssignment.init(space:))
        let open = assignment.flatMap {
            model.browser.presentedUnlockedSpace(matching: $0, accessController: model.spaceAccess)
        }
        let pins = open?.shownPins ?? []
        Menu {
            ForEach(pins) { tab in
                Button(tab.title, systemImage: "pin") {
                    guard let assignment,
                        model.browser.presentedUnlockedSpace(matching: assignment, accessController: model.spaceAccess)
                            != nil
                    else { return }
                    model.browser.selectTab(tab.id)
                    model.pages.select()
                }
            }
        } label: {
            Label(title, systemImage: symbol)
        }
        .disabled(pins.isEmpty)
    }
}
