import Foundation

extension SidebarLiftPlaced {
    /// Only the sidebar that placed the lift settles its rows and selection.
    @MainActor func apply(to state: CoreState) {}
}
