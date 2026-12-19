import SwiftUI

/// Hands the layout editor's pieces to the AppKit canvas that draws and moves
/// them, with what each piece draws from and the environment SwiftUI gives
/// the editor.
struct BrowserLayoutEditorCanvasView: NSViewRepresentable {
    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    /// What the pieces draw from, outside the editor's own editing.
    let pieces: BrowserLayoutPieceContext
    /// The layout every window wears, which moves the pieces when it
    /// changes.
    let layout: DeviceLayout?
    /// Where any layout stands in the editor, which the canvas asks of each
    /// draft it draws.
    let measure: @MainActor (DeviceLayout) -> BrowserLayoutEditorCanvas.Measure
    let selection: UUID?
    let takesChanges: Bool
    /// Whether a bar's edge follows the pointer.
    var followsBar = false

    // MARK: - Actions - Hosting

    func makeNSView(context: Context) -> BrowserLayoutEditorCanvas {
        BrowserLayoutEditorCanvas(session: session)
    }

    func updateNSView(_ canvas: BrowserLayoutEditorCanvas, context: Context) {
        let environment = context.environment
        let scene = BrowserLayoutEditorCanvas.Scene(
            layout: layout, measure: measure, selection: selection, takesChanges: takesChanges,
            reduceMotion: environment.accessibilityReduceMotion, followsBar: followsBar)
        let (pieces, session) = (pieces, session)
        let painter = BrowserLayoutEditorCanvas.Painter(
            piece: { piece, form, plan in
                BrowserLayoutEditorPieceContent(
                    piece: piece, form: form, context: pieces.planned(plan), session: session,
                    environment: environment)
            },
            badge: { BrowserLayoutEditorRemoveBadge() },
            caption: { BrowserLayoutEditorProblemCaption(message: $0, environment: environment) },
            isDark: environment.colorScheme == .dark, ink: environment.spaceChromeForeground ?? .primary)
        canvas.update(scene, painter: painter)
    }
}
