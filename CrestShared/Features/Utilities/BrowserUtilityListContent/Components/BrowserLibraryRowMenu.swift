import SwiftUI

// MARK: - Types

/// What the menus of a Library list's rows act on. Recycled rows can move
/// between lists, so this changes only when their owner does or a pending
/// query makes the menus unavailable.
struct BrowserLibraryRowActions: Equatable {
    let browser: BrowserStore
    let assignment: BrowserSpaceRuntimeAssignment
    let draft: LibraryDraft

    func page(for item: BrowserUtilityListItem) -> LibraryPageChoice? {
        switch item {
        case .archive(let row): LibraryPageChoice(visit: draft.visit, rowID: row.id, isArchive: true)
        case .history(let row): LibraryPageChoice(visit: draft.visit, rowID: row.id, isArchive: false)
        case .download: nil
        }
    }

    @MainActor func open(_ item: BrowserUtilityListItem, then didOpen: (() -> Void)?) {
        guard let choice = page(for: item) else { return }
        let before = browser.shownTab?.id
        browser.chooseInWindow(.libraryPageChoice(choice))
        if let didOpen, let selected = browser.shownTab?.id, selected != before { didOpen() }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.browser === rhs.browser && lhs.assignment == rhs.assignment && lhs.draft.visit == rhs.draft.visit
    }
}

extension EnvironmentValues {
    @Entry var libraryRowActions: BrowserLibraryRowActions?
}

/// The context menu of a row or tile of the Library, which the core lays out
/// for the records the row holds and the list it stands in.
struct BrowserLibraryRowMenu: ViewModifier {
    // MARK: - Variables

    let item: BrowserUtilityListItem

    @Environment(\.libraryRowActions) private var library

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        content.contextMenu {
            if let library { rows(in: library) }
        }
    }

    @ViewBuilder private func rows(in library: BrowserLibraryRowActions) -> some View {
        if let page = library.page(for: item) {
            CoreMenuContent(browser: library.browser, assignment: library.assignment, follow: follow) { _ in
                LibraryRowMenu(visit: page.visit, rowID: page.rowID, isArchive: page.isArchive)
            }
        } else if case .download(let row) = item {
            CoreMenuContent(browser: library.browser, assignment: library.assignment, follow: follow) { _ in
                DownloadRowMenu(
                    workspaceID: library.browser.family.workspaceID, windowID: library.browser.windowID,
                    spaceID: library.assignment.spaceID, downloadID: row.id, surface: library.draft.surface)
            }
        }
    }

    // MARK: - Actions - Following

    private func follow(_ action: MenuReply) {
        guard case .chooseUtilityFilter(let chosen) = action else { return }
        library?.browser.library.accept(chosen.draft)
    }
}
