import SwiftUI

/// A button's own setting in the editor's column: whether it leaves its row
/// while what it does can't run. The Site Controls, which a site asks from,
/// always stand.
struct BrowserLayoutActionSettings: View {
    // MARK: - Static Variables

    /// What the setting is called, on a button of its own and one an address
    /// field holds.
    static let title: LocalizedStringResource = "Hide When Unavailable"

    // MARK: - Variables

    let editing: BrowserLayoutPieceSettings

    // MARK: - Actions - Presentation

    var body: some View {
        if editing.piece.part.command?.button?.view.mayHide == true {
            BrowserLayoutSettingsOption(
                title: Self.title,
                note: "It leaves its place while it can’t be used, and comes back once you’ve moved away.",
                isOn: Binding(
                    get: { editing.piece.hides },
                    set: { editing.session.setHides(editing.piece.id, $0) }))
        }
    }
}
