//
//  BrowserLayoutRowOverflow.swift
//  CrestMac
//

import SwiftUI

/// The More button at the end of a row too narrow for all its pieces, whose
/// menu does what the folded pieces do. A piece with nothing to do from a
/// menu, such as a title or a spacer, folds away without a row of its own.
struct BrowserLayoutRowOverflow: View {
    // MARK: - Static Variables

    static let width: CGFloat = 30

    // MARK: - Variables

    /// The pieces the row folded, in the row's order.
    let folded: [LayoutPiece]
    let context: BrowserLayoutPieceContext

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var model: BrowserRootModel { context.model }

    // MARK: - Actions - Presentation

    var body: some View {
        Menu {
            Group {
                ForEach(folded) { piece in
                    item(for: piece.kind)
                }
            }
            .crestMenuActionLabelStyle()
        } label: {
            Label("More", systemImage: "ellipsis")
                .labelStyle(.iconOnly)
                .frame(width: BrowserLayoutRowOverflow.width, height: 28)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(Text("More"))
        .accessibilityIdentifier("browser-layout-row-overflow")
        // The button stays mounted while nothing folds, so the row knows its
        // width before the first piece folds.
        .opacity(folded.isEmpty ? 0 : 1)
        .allowsHitTesting(!folded.isEmpty)
        .accessibilityHidden(folded.isEmpty)
    }

    // MARK: - Actions - Items

    @ViewBuilder private func item(for kind: LayoutPieceKind) -> some View {
        let title = String(localized: kind.title)
        if kind == .reload {
            let port = BrowserSidebarNavigationPort(
                pages: model.pages, browser: model.browser, showHistory: { model.chrome.presentUtility(.history) })
            Button(title, systemImage: kind.symbol, action: port.reload)
                .disabled(!port.hasActivePage())
        } else if kind == .sidebarButton {
            let action = model.sidebarPresentation.sidebarToggleAction
            Button(String(localized: action.title), systemImage: kind.symbol) {
                model.toggleSidebar(reduceMotion: reduceMotion)
            }
            .disabled(context.plan.primary == nil)
        } else if kind == .newTab {
            Button(title, systemImage: kind.symbol, action: model.openNewTab)
        } else if kind == .library {
            Button(title, systemImage: kind.symbol, action: context.sidebar.utilityPresentation.toggleLibrary)
        } else if kind == .downloads {
            Button(title, systemImage: kind.symbol) { context.sidebar.utilityPresentation.present(.downloads) }
        } else if kind == .share {
            Button(title, systemImage: kind.symbol) { model.pages.activePage?.sharePage() }
                .disabled(model.pages.activePage == nil)
        } else if kind == .spaceSwitcher {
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
        }
    }
}
