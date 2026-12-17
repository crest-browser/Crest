import SwiftUI

/// What a cell of the layout editor's canvas draws for one piece: the piece
/// as it stands where it is placed, on the Space's colors, standing for its
/// control rather than acting. The cell draws the plate under it, and the
/// canvas takes every press over it, so the piece answers the pointer as
/// one.
struct BrowserLayoutEditorPieceContent: View {
    // MARK: - Variables

    let piece: LayoutPiece
    let form: BrowserLayoutPieceForm
    /// What the piece draws from, outside the editor's own editing.
    let context: BrowserLayoutPieceContext
    let session: BrowserLayoutEditorSession
    /// The environment SwiftUI gave the canvas.
    let environment: EnvironmentValues

    // MARK: - Actions - Presentation

    var body: some View {
        BrowserLayoutPieceView(piece: piece, form: form, context: context)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
            .environment(\.browserLayoutIsPicture, true)
            .modifier(
                SpaceForegroundBlend(
                    spaces: context.sidebar.availableSpaces, selectedSpaceID: context.model.browser.selectedSpaceID)
            )
            .modifier(
                SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: context.model.browser.shownSpace)
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(piece.kind.title))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: Text("Move Earlier")) { session.step(piece, backwards: true) }
            .accessibilityAction(named: Text("Move Later")) { session.step(piece, backwards: false) }
            .accessibilityAction(named: Text("Remove")) { session.remove(piece) }
            .environment(\.self, environment)
    }
}
