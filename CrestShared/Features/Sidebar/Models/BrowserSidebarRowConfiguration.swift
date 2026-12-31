import SwiftUI

/// What a sidebar row can still show or edit after its menu closes. Each
/// kind of row identifies its item and checks that the Space still holds it.
@MainActor
protocol BrowserSidebarRowConfiguration: Sendable {
    associatedtype RowAssignment: Equatable & Sendable

    var context: BrowserSidebarListContext { get }
    var assignment: BrowserSpaceRuntimeAssignment { get }
    var spacePresentation: SidebarSpacePresentation? { get }
    var runtimeAssignment: RowAssignment { get }
    var isInSpace: Bool { get }
    var canShowEditor: Bool { get }
}

extension BrowserSidebarRowConfiguration {
    // MARK: - Variables

    var spaceID: UUID { assignment.spaceID }
    var profileID: UUID { assignment.profileID }
    var browser: BrowserStore { context.browser }
    var spaceAccess: BrowserSpaceAccessController { context.spaceAccess }
    var capabilities: BrowserInteractionCapabilities { context.capabilities }

    /// An inactive page can still draw its rows while another Space is selected.
    var isAvailableForDisplay: Bool {
        guard let spacePresentation else { return isCurrentAndUnlocked }
        return spacePresentation.isAvailable(matching: assignment) && isInSpace
    }

    /// Actions require the unlocked Space and profile the row was drawn for.
    var isCurrentAndUnlocked: Bool { context.isCurrent(assignment) && isInSpace }

    var canShowEditor: Bool { isAvailableForDisplay }

    // MARK: - Actions - Editing

    func presents(_ request: RowAssignment?) -> Bool {
        request == runtimeAssignment && canShowEditor
    }

    /// A completion belongs to the row that opened the editor, even when
    /// the list has since reused its cell.
    func accepts(_ request: RowAssignment?) -> Bool {
        request == runtimeAssignment && isCurrentAndUnlocked
    }

    /// A picker or confirmation remembers the row it opened on. A late
    /// dismissal leaves a replacement row's presentation alone.
    func presentation(
        for request: Binding<RowAssignment?>, willBegin: (@MainActor () -> Void)? = nil
    ) -> Binding<Bool> {
        Binding {
            presents(request.wrappedValue)
        } set: { presented in
            if presented {
                guard isCurrentAndUnlocked else { return }
                willBegin?()
                request.wrappedValue = runtimeAssignment
            } else if request.wrappedValue == runtimeAssignment {
                request.wrappedValue = nil
            }
        }
    }
}
