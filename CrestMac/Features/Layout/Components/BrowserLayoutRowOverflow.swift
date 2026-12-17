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
    // MARK: - Static Variables

    static let width: CGFloat = 30

    /// The pieces with something to do from the menu.
    private static let actingKinds: Set<LayoutPieceKind> = [
        .back, .forward, .reload, .sidebarButton, .pinnedTabs, .spaceSwitcher, .newTab, .library, .downloads, .share,
    ]

    // MARK: - Variables

    /// The pieces the row folded, in the row's order.
    let folded: [LayoutPiece]
    let context: BrowserLayoutPieceContext

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var model: BrowserRootModel { context.model }

    /// The folded pieces the menu has a row for.
    private var acting: [LayoutPiece] {
        folded.filter { BrowserLayoutRowOverflow.actingKinds.contains($0.kind) }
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
        .opacity(acting.isEmpty ? 0 : 1)
        .allowsHitTesting(!acting.isEmpty)
        .accessibilityHidden(acting.isEmpty)
    }

    // MARK: - Actions - Items

    @ViewBuilder private func item(for kind: LayoutPieceKind) -> some View {
        let title = String(localized: kind.title)
        let port = BrowserSidebarNavigationPort(
            pages: model.pages, browser: model.browser, showHistory: { model.chrome.presentUtility(.history) })
        if kind == .back {
            Button(title, systemImage: kind.symbol, action: port.goBack)
                .disabled(!port.canGoBack())
        } else if kind == .forward {
            Button(title, systemImage: kind.symbol, action: port.goForward)
                .disabled(!port.canGoForward())
        } else if kind == .reload {
            let isLoading = port.isLoading()
            Button(
                isLoading ? String(localized: "Stop Loading") : title,
                systemImage: isLoading ? "xmark" : kind.symbol, action: port.reloadOrStop
            )
            .disabled(!port.hasActivePage())
        } else if kind == .pinnedTabs {
            pinnedTabs(title: title, symbol: kind.symbol)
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
                .disabled(!model.showsUtilityPane)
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

    /// The shown Space's pinned tabs, each of which shows its page.
    @ViewBuilder private func pinnedTabs(title: String, symbol: String) -> some View {
        let pins = model.browser.shownSpace?.shownPins ?? []
        Menu {
            ForEach(pins) { tab in
                Button(tab.title, systemImage: "pin") {
                    model.browser.selectTab(tab.id)
                    model.pages.select()
                }
            }
        } label: {
            Label(title, systemImage: symbol)
        }
        .disabled(pins.isEmpty || context.isShownSpaceLocked)
    }
}
