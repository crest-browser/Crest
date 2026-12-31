import SwiftUI

// MARK: - Types

/// What the menus of a Library list's rows act on. Recycled rows can move
/// between lists, so this changes only when their owner does or a pending
/// query makes the menus unavailable.
struct BrowserLibraryRowActions: Equatable {
    let browser: BrowserStore
    let assignment: BrowserSpaceRuntimeAssignment
    let draft: LibraryDraft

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
        switch item {
        case .archive(let row):
            page(row.id, isArchive: true, in: library)
        case .history(let row):
            page(row.id, isArchive: false, in: library)
        case .download(let row):
            CoreMenuContent(browser: library.browser, assignment: library.assignment, follow: follow) { _ in
                DownloadRowMenu(
                    workspaceID: library.browser.family.workspaceID, windowID: library.browser.windowID,
                    spaceID: library.assignment.spaceID, downloadID: row.id, surface: library.draft.surface)
            }
        }
    }

    private func page(_ id: UUID, isArchive: Bool, in library: BrowserLibraryRowActions) -> some View {
        CoreMenuContent(browser: library.browser, assignment: library.assignment, follow: follow) { _ in
            LibraryRowMenu(visit: library.draft.visit, rowID: id, isArchive: isArchive)
        }
    }

    // MARK: - Actions - Following

    private func follow(_ action: MenuReply) {
        guard case .chooseUtilityFilter(let chosen) = action else { return }
        library?.browser.library.accept(chosen.draft)
    }
}
