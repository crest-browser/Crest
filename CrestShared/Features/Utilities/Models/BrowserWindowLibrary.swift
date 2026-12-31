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
        return active?.visit.viewID
    }

    fileprivate func dismiss(_ id: UUID?) {
        guard let id, id == active?.visit.viewID else { return }
        active = nil
        _ = try? core.send(CloseWindowLibrary(windowID: windowID, viewID: id))
    }

    /// An outgoing sheet cannot acknowledge arrivals for its replacement.
    fileprivate func acknowledgeDownloads(in id: UUID) {
        guard let visit = active?.visit, visit.viewID == id else { return }
        _ = try? core.send(AcknowledgeDownloads(visit: visit))
    }

    // MARK: - Actions - Editing

    func search(for surface: UtilitySurface?, in space: SpaceModel?) -> Binding<String> {
        guard let id = draft(for: surface, in: space)?.visit.viewID else { return .constant("") }
        return Binding(
            get: { self.active?.visit.viewID == id ? self.active?.searchText ?? "" : "" },
            set: { text in
                self.update(SearchWindowLibrary(windowID: self.windowID, viewID: id, text: text))
            })
    }

    func edit(_ edit: LibraryFilterEdit, replacing chip: LibraryChip?, in id: UUID?) {
        guard let id else { return }
        update(EditWindowLibrary(windowID: windowID, viewID: id, editing: chip, edit: edit))
    }

    func clear(_ review: LibraryReview) {
        _ = try? core.send(review.clear)
    }

    func accept(_ draft: LibraryDraft) {
        guard let active, draft.visit.viewID == active.visit.viewID, draft.visit.revision > active.visit.revision else {
            return
        }
        self.active = draft
    }

    private func update(_ intent: some WindowLibraryIntent) {
        if let changed = reply(to: intent) { accept(changed) }
    }

    private func reply(to intent: some Intent) -> LibraryDraft? {
        (try? core.send(intent))?.compactMap(\.libraryDraftChanged).first { $0.draft.visit.windowID == windowID }?.draft
    }
}

/// The sidebar and the phone sheet can trade places. An outgoing presenter
/// can only put away the view it opened.
struct BrowserLibraryPresenter: ViewModifier {
    private struct ViewRequest: Equatable {
        let surface: UtilitySurface?
        let space: BrowserSpaceRuntimeAssignment?
    }

    private struct VisibleDownloads: Equatable {
        let viewID: UUID
        let revision: UInt64
    }

    private let library: BrowserWindowLibrary
    private let downloadRevision: UInt64?
    private let request: ViewRequest
    @State private var viewID: UUID?

    init(
        browser: BrowserStore, surface: UtilitySurface?, spaceAccess: BrowserSpaceAccessController,
        requiring owner: BrowserSpaceRuntimeAssignment? = nil, showsPane: Bool = true
    ) {
        library = browser.library
        let assignment = browser.shownSpace.flatMap { space -> BrowserSpaceRuntimeAssignment? in
            guard !space.isDeleting, !spaceAccess.isLocked(space) else { return nil }
            return BrowserSpaceRuntimeAssignment(space: space)
        }
        request = ViewRequest(surface: surface, space: owner == nil || owner == assignment ? assignment : nil)
        if showsPane, surface?.readsDownloads == true, let space = request.space {
            downloadRevision = browser.core.state.downloadListRevisions[space.profileID] ?? 0
        } else {
            downloadRevision = nil
        }
    }

    private var downloads: VisibleDownloads? {
        guard let viewID, let downloadRevision else { return nil }
        return VisibleDownloads(viewID: viewID, revision: downloadRevision)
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
            .onChange(of: downloads) { _, shown in
                if let shown { library.acknowledgeDownloads(in: shown.viewID) }
            }
            .onDisappear { library.dismiss(viewID) }
    }
}
