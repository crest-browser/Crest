import SwiftUI

/// What a component's own settings in the editor's column change: the piece
/// selected, where it stands in the layout being edited, that layout as the
/// core describes it, the session that applies a change, and the device's appearance its look reads.
@MainActor
struct BrowserLayoutPieceSettings {
    // MARK: - Variables

    let piece: LayoutPiece
    let placement: BrowserLayoutEditorFrames.Placement?
    let plan: BrowserLayoutPlan
    let session: BrowserLayoutEditorSession

    var appearance: BrowserDeviceAppearanceStore { .shared }

    /// How the piece stands where it is placed: across a bar or a row, down
    /// a rail, or down a wide side.
    var form: BrowserLayoutPieceForm? { placement?.form }

    // MARK: - Mutators

    /// Grows the piece down a wide side to the rows the most pins any Space
    /// has need at the count a row now holds, as far as the side lets it.
    func holdPins() {
        guard let placement, !piece.grows, let least = placement.span?.minimum, Int(piece.units) < least else { return }
        session.resize(piece.sized(units: least, grows: false))
    }
}
