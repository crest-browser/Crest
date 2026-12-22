import SwiftUI

/// What an editable piece needs from the editor: the session it edits, and
/// the layout as the editor draws it, which a drag begun now aims by.
struct BrowserLayoutEditorContext {
    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let plan: BrowserLayoutPlan
    let frame: BrowserLayoutEditorFrame

    // MARK: - Actions - Dragging

    /// Picks `piece` up at `location`, in the press that began at `press`,
    /// aimed by the layout as the editor last drew it.
    @MainActor func lift(_ piece: LayoutPiece, at location: CGPoint, pressedAt press: CGPoint) {
        let (plan, frame) = session.drawn ?? (plan, frame)
        session.lift(
            piece, at: location, pressedAt: press,
            aim: BrowserLayoutEditorTargeting(plan: plan, frame: frame, frames: session.frames))
    }

    /// Moves the dragged piece to `location`, over where it would land there.
    @MainActor func move(to location: CGPoint) {
        session.move(to: location, over: session.target(at: location))
    }
}
