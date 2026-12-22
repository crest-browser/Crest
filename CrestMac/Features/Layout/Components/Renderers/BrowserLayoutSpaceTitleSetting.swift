import SwiftUI

/// The switch that stands the open tabs down a wide side without the Space's
/// title over them, in the editor's column. A layout that names the Space
/// nowhere else keeps the title.
struct BrowserLayoutSpaceTitleSetting: View {
    // MARK: - Variables

    let editing: BrowserLayoutPieceSettings

    // MARK: - Actions - Presentation

    var body: some View {
        let namesSpace = editing.plan.namesSpace
        BrowserLayoutSettingsOption(
            title: "Hide Space Title",
            note: namesSpace
                ? "The Space Selector shows the Space. Saved tabs stay open."
                : "Add a Space Selector to hide it.",
            isOn: Binding(
                get: { namesSpace && editing.piece.hidesTitle },
                set: { editing.session.setHidesTitle(of: editing.piece, $0) })
        )
        .disabled(!namesSpace)
    }
}
