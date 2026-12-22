import Foundation

extension PageRehosted: FollowedChange {
    /// The `PageChanged` before it carries the page on its new engine; those
    /// who tell the person about the move follow this change.
    @MainActor func apply(to state: CoreState) {}
}

extension ProtectedMediaUnplayable {
    /// The Apple apps always have an engine that plays protected media, so a
    /// page moves there (`PageRehosted`) and this never arrives; the read
    /// model keeps nothing. It sits beside the move it stands in for, so the
    /// Xcode project needs no new file.
    @MainActor func apply(to state: CoreState) {}
}
