import SwiftUI

/// Hands the layout editor's pieces to the AppKit canvas that draws and moves
/// them, with what each piece draws from and the environment SwiftUI gives
/// the editor.
struct BrowserLayoutEditorCanvasView: NSViewRepresentable {
    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    /// What the pieces draw from, outside the editor's own editing.
    let pieces: BrowserLayoutPieceContext
    let plan: BrowserLayoutPlan
    let frame: BrowserLayoutEditorFrame
    /// The layout the plan draws, which moves the pieces when it changes.
    let rendered: DeviceLayout?
    let drag: BrowserLayoutEditorSession.Drag?
    let selection: UUID?
    let takesChanges: Bool

    // MARK: - Actions - Hosting

    func makeNSView(context: Context) -> BrowserLayoutEditorCanvas {
        BrowserLayoutEditorCanvas(session: session)
    }

    func updateNSView(_ canvas: BrowserLayoutEditorCanvas, context: Context) {
        let environment = context.environment
        let scene = BrowserLayoutEditorCanvas.Scene(
            plan: plan, frame: frame, frames: BrowserLayoutEditorFrames(plan: plan, frame: frame), rendered: rendered,
            drag: drag, selection: selection, takesChanges: takesChanges,
            reduceMotion: environment.accessibilityReduceMotion)
        let (pieces, session) = (pieces, session)
        let painter = BrowserLayoutEditorCanvas.Painter(
            piece: { piece, form in
                BrowserLayoutEditorPieceContent(
                    piece: piece, form: form, context: pieces, session: session, environment: environment)
            },
            card: { BrowserLayoutEditorCardContent(context: pieces, environment: environment) },
            badge: { BrowserLayoutEditorRemoveBadge(context: pieces, environment: environment) },
            caption: { BrowserLayoutEditorProblemCaption(message: $0, environment: environment) },
            isDark: environment.colorScheme == .dark)
        canvas.update(scene, painter: painter)
    }
}
