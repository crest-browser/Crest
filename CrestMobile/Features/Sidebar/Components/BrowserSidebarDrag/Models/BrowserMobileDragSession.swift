import UIKit
import UniformTypeIdentifiers

/// Completion belongs to the native session that captured it, not the row's
/// latest SwiftUI value. UIKit may report both cancellation and session end.
@MainActor
final class BrowserMobileDragSession {
    // MARK: - Variables

    let item: UIDragItem
    weak var source: BrowserMobileDragAnchor?
    var previewShape: BrowserTabDragPreviewShape?
    var isDropping = false
    var previewView: UIView?
    var sourceFrame = CGRect.zero
    private var completion: (() -> Void)?

    // MARK: - Initializers

    init(provider: NSItemProvider, completion: @escaping () -> Void) {
        item = UIDragItem(itemProvider: provider)
        self.completion = completion
    }

    // MARK: - Actions - Session

    /// Stages `item`'s lift from `section` and answers the session that
    /// carries it, whose end cancels that lift and never a later one.
    static func lifting(
        _ item: BrowserSidebarReorderItem, from section: BrowserSidebarReorderSection,
        in reorder: BrowserSidebarReorderContext
    ) -> BrowserMobileDragSession {
        reorder.state.stage(item: item, section: section, plan: reorder.plan(for: item))
        let payload = (try? JSONEncoder().encode(item.dragged)) ?? Data()
        let token = reorder.state.sessionToken
        return BrowserMobileDragSession(
            provider: NSItemProvider(item: payload as NSData, typeIdentifier: UTType.json.identifier)
        ) {
            guard let token else { return }
            reorder.state.cancel(session: token)
        }
    }

    func finish() {
        let action = completion
        completion = nil
        action?()
    }
}
