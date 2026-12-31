import SwiftUI

/// The core keeps the drafts. The window renders only the one its current
/// view received, and returns that view's identity with every edit.
@Observable
@MainActor
final class BrowserWindowLibrary {
    // MARK: - Variables

    private let windowID: UUID
    private let core: CrestCore
    private var active: LibraryDraft?

    // MARK: - Initializers

    init(windowID: UUID, core: CrestCore) {
        self.windowID = windowID
        self.core = core
    }

    // MARK: - Actions - Presentation

    func draft(for surface: UtilitySurface?, in space: SpaceModel?) -> LibraryDraft? {
        guard let active, active.surface == surface, active.spaceID == space?.id, active.profileID == space?.profileID
        else { return nil }
        return active
    }

    fileprivate func present(_ surface: UtilitySurface, in space: BrowserSpaceRuntimeAssignment) -> UUID? {
        active = reply(
            to: ShowWindowLibrary(
                windowID: windowID, spaceID: space.spaceID, profileID: space.profileID, surface: surface))
        return active?.id
    }

    fileprivate func dismiss(_ id: UUID?) {
        guard let id, id == active?.id else { return }
        active = nil
        _ = try? core.send(CloseWindowLibrary(windowID: windowID, viewID: id))
    }

    // MARK: - Actions - Editing

    func search(for surface: UtilitySurface?, in space: SpaceModel?) -> Binding<String> {
        guard let id = draft(for: surface, in: space)?.id else { return .constant("") }
        return Binding(
            get: { self.active?.id == id ? self.active?.searchText ?? "" : "" },
            set: { text in
                self.update(SearchWindowLibrary(windowID: self.windowID, viewID: id, text: text))
            })
    }

    func edit(_ edit: LibraryFilterEdit, replacing chip: LibraryChip?, in id: UUID?) {
        guard let id else { return }
        update(EditWindowLibrary(windowID: windowID, viewID: id, editing: chip, edit: edit))
    }

    func clear(_ selection: LibrarySelection, in id: UUID?) {
        guard let id else { return }
        _ = try? core.send(ClearWindowLibrary(windowID: windowID, viewID: id, selection: selection))
    }

    func accept(_ draft: LibraryDraft) {
        guard let active, draft.id == active.id, draft.revision > active.revision else { return }
        self.active = draft
    }

    private func update(_ intent: some WindowLibraryIntent) {
        if let changed = reply(to: intent) { accept(changed) }
    }

    private func reply(to intent: some Intent) -> LibraryDraft? {
        (try? core.send(intent))?.compactMap(\.libraryDraftChanged).first { $0.windowID == windowID }?.draft
    }
}

/// The sidebar and the phone sheet can trade places. An outgoing presenter
/// can only put away the view it opened.
struct BrowserLibraryPresenter: ViewModifier {
    private struct ViewRequest: Equatable {
        let surface: UtilitySurface?
        let space: BrowserSpaceRuntimeAssignment?
    }

    private let library: BrowserWindowLibrary
    private let request: ViewRequest
    @State private var viewID: UUID?

    init(
        browser: BrowserStore, surface: UtilitySurface?, spaceAccess: BrowserSpaceAccessController,
        requiring owner: BrowserSpaceRuntimeAssignment? = nil
    ) {
        library = browser.library
        let assignment = browser.shownSpace.flatMap { space -> BrowserSpaceRuntimeAssignment? in
            guard !space.isDeleting, !spaceAccess.isLocked(space) else { return nil }
            return BrowserSpaceRuntimeAssignment(space: space)
        }
        request = ViewRequest(surface: surface, space: owner == nil || owner == assignment ? assignment : nil)
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: request, initial: true) {
                if let surface = request.surface, let space = request.space {
                    viewID = library.present(surface, in: space)
                } else {
                    library.dismiss(viewID)
                    viewID = nil
                }
            }
            .onDisappear { library.dismiss(viewID) }
    }
}
