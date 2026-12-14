import GameController
import SwiftUI

/// Resolves lifted items for the inert preview window above browser content.
/// A carried split card takes precedence over a sidebar lift, and a sidebar
/// lift over a carried extension tile.
struct BrowserRootDragPreviewLayer: View {
    let model: BrowserRootModel
    let reduceMotion: Bool

    @Environment(\.browserWindowCornerRadius) private var windowCornerRadius

    private var appearance: BrowserChromeAppearance { .device(windowCornerRadius: windowCornerRadius) }

    var body: some View {
        let reorder = sidebarReorder
        let session = reorder.sessionToken
        BrowserDragPreviewWindowBridge(
            content: content,
            sidebarReorder: reorder
        )
        .frame(width: 0, height: 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: session) {
            guard let session else { return }
            await watchEscape(for: session, in: reorder)
        }
    }

    /// The window survives a swipe even when the source row goes away.
    /// Listen for Escape during pointer tracking when AppKit may not deliver
    /// the key to the sidebar. The keyboard can connect after the lift starts.
    private func watchEscape(for session: BrowserDragSessionToken, in reorder: BrowserSidebarReorderState) async {
        let connections = NotificationCenter.default.notifications(named: .GCKeyboardDidConnect).map { _ in () }
        var key: GCControllerButtonInput?
        func connect() {
            key?.pressedChangedHandler = nil
            guard let escape = GCKeyboard.coalesced?.keyboardInput?.button(forKeyCode: .escape),
                escape.pressedChangedHandler == nil
            else { return }
            key = escape
            escape.pressedChangedHandler = { [weak reorder, weak browser = model.browser] _, _, pressed in
                guard pressed else { return }
                Task { @MainActor in
                    guard NSApp.isActive, let reorder, reorder.sessionToken == session else { return }
                    reorder.abandon()
                    browser?.tabMultiSelection.clear()
                }
            }
        }
        connect()
        defer { key?.pressedChangedHandler = nil }
        for await _ in connections { connect() }
    }

    private var content: BrowserDragPreviewWindowContent? {
        if let card = splitCardLiftContent {
            return .splitCardLift(card)
        }
        if let sidebar = sidebarLiftContent {
            return .sidebarLift(sidebar)
        }
        if let lift = model.extensionTileLift.lift {
            return .extensionTileLift(
                .init(lift: lift, pointer: model.extensionTileLift.pointer, reduceMotion: reduceMotion))
        }
        return nil
    }

    /// A carried card always belongs to the Space on show: only presented cards
    /// can be picked up, and a Space change ends the carry with the row it came
    /// from.
    private var splitCardLiftContent: BrowserSplitCardLiftPreviewContent? {
        guard let lift = model.splitCardLift.lift,
            let space = model.browser.shownSpace,
            let tab = space.shownTab(lift.tabID)
        else { return nil }
        return BrowserSplitCardLiftPreviewContent(
            favicon: BrowserTabFaviconSubject(tab: tab, image: model.browser.core.state.favicons.icon(of: tab.id)),
            title: tab.shownTitle,
            profileID: space.profileID,
            snapshot: lift.snapshot,
            origin: lift.previewOrigin,
            size: lift.cardSize,
            // A borderless card has square corners only because it meets the
            // window's edges; lifted away from them, it rounds like a page.
            cornerRadius: appearance.borderless
                ? BrowserChromeLayout.pageCornerRadius
                : appearance.pageCornerRadius,
            grabFraction: lift.grabFraction,
            isSettling: lift.isSettling,
            reduceMotion: reduceMotion
        )
    }

    /// The sidebar surface whose lift is travelling: the cards of the Space
    /// manager on show while they carry one, and otherwise the window's
    /// sidebar.
    private var sidebarReorder: BrowserSidebarReorderState {
        if let board = model.spaceBoardDrag?.rows.sidebarReorderState, board.liftPreview != nil { return board }
        return model.sidebarInteraction.sidebarReorderState
    }

    /// A lifted row belongs to a Space the window lays out: the one on show,
    /// or, on the Space manager, the one whose card it was lifted from.
    private var sidebarLiftContent: BrowserSidebarLiftPreviewContent? {
        guard let lift = sidebarReorder.liftPreview,
            let space = model.browser.spaceModel(matching: lift.item.spaceAssignment),
            let subject = subject(for: lift.item, in: space)
        else { return nil }
        return BrowserSidebarLiftPreviewContent(
            subject: subject,
            favicons: model.browser.core.state.favicons,
            lift: lift,
            reduceMotion: reduceMotion,
            selectedTabID: model.browser.selectedTabID(in: space.id),
            loadedTabIDs: model.pages.retainedTabIDs
        )
    }

    private func subject(
        for item: BrowserSidebarReorderItem,
        in space: SpaceModel
    ) -> BrowserSidebarLiftPreviewSubject? {
        let reorder = sidebarReorder
        if item.selection != nil, let lift = reorder.liftPreview {
            let rows = BrowserSidebarSelectionPreviewRow.resolve(
                lift.previewRows, in: space,
                contentIndent: { reorder.contentIndent(of: $0.section, in: $0.space) },
                folderRows: { folderID in
                    reorder.folderPreviewRows(
                        for: .folder(
                            BrowserFolderDragItem(
                                folderID: folderID, spaceID: space.id, profileID: space.profileID)))
                })
            return rows.isEmpty ? nil : .selection(rows)
        }
        return item.liftPreviewSubject(in: space, previewRows: reorder.liftPreview?.previewRows ?? [])
    }
}
