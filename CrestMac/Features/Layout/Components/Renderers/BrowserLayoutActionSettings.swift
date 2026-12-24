import SwiftUI

/// A button's own settings in the editor's column, and a group's: the group
/// drawn large, whose buttons a drag reorders and a click picks, once one is
/// picked what it does, how they share their room, the actions that may join
/// them, and whether a button leaves its row while what it does can't run.
/// The Site Controls, which a site asks from, always stand. A group that
/// holds nothing yet says how to fill it.
struct BrowserLayoutActionSettings: View {
    // MARK: - Static Variables

    /// What the setting is called, on a button of its own and one an address
    /// field holds.
    static let title: LocalizedStringResource = "Hide When Unavailable"
    /// The most arrangements a line of the column shows with their whole names.
    private static let arrangementsPerLine = 3

    // MARK: - Variables

    let editing: BrowserLayoutPieceSettings

    private var session: BrowserLayoutEditorSession { editing.session }
    private var piece: LayoutPiece { editing.piece }

    /// How the group's buttons stand where its place leaves them one way to,
    /// whatever their arrangement: in one of a bar's two rows, too low to
    /// stack them, and down a rail, too narrow for two. Nil anywhere else.
    private var onlyWay: LocalizedStringResource? {
        if editing.placement?.sharesBar == true { return "In one of a bar’s two rows they stand side by side." }
        if editing.form?.isRail == true { return "In a rail they stand one above another." }
        return nil
    }

    /// The button the settings are of: the one picked in a group, or none while
    /// the group itself is, and a plain button itself.
    private var button: LayoutPiece? {
        piece.isGroup ? piece.buttons.first { $0.id == session.button } : piece.buttons.first
    }

    // MARK: - Actions - Presentation

    var body: some View {
        if piece.isGroup, !piece.buttons.isEmpty {
            let offers = (try? session.core.query(OfferLayoutSplits(piece: piece)))?.splits ?? []
            BrowserLayoutSettingsSection(title: "Buttons") {
                VStack(alignment: .leading, spacing: CrestSpacing.small) {
                    BrowserLayoutGroupPicture(piece: piece, picked: button?.id, session: session)
                    if let button {
                        buttonRow(button)
                        hiding(
                            button,
                            note:
                                "The others fill its place while it can’t be used. It comes back once you’ve moved away."
                        )
                    }
                }
            }
            if offers.count > 1 || (piece.buttons.count > 1 && onlyWay != nil) {
                arrangements(offers)
            }
            joining
        } else {
            joining
            if let button {
                hiding(
                    button, note: "It leaves its place while it can’t be used, and comes back once you’ve moved away.")
            }
        }
    }

    /// Whether `button` leaves its row while it can't be used, for one that
    /// may.
    @ViewBuilder
    private func hiding(_ button: LayoutPiece, note: LocalizedStringResource) -> some View {
        if button.part.command?.button?.view.mayHide == true {
            BrowserLayoutSettingsOption(
                title: Self.title, note: note,
                isOn: Binding(
                    get: { button.hides },
                    set: { session.setHides(button.id, $0) }))
        }
    }

    // MARK: - Actions - A Group

    /// The picked button by name, with a menu moving it among the others, out
    /// to a place of its own, or out of the layout.
    private func buttonRow(_ button: LayoutPiece) -> some View {
        let index = piece.buttons.firstIndex { $0.id == button.id } ?? 0
        return HStack(spacing: CrestSpacing.small) {
            Label {
                Text(button.part.title)
            } icon: {
                Image(systemName: button.part.symbol)
            }
            .fontWeight(.semibold)
            .lineLimit(1)
            Spacer(minLength: CrestSpacing.small)
            Menu {
                Group {
                    Button("Move Earlier", systemImage: "arrow.backward") { session.reorder(button.id, to: index - 1) }
                        .disabled(index == 0)
                    Button("Move Later", systemImage: "arrow.forward") { session.reorder(button.id, to: index + 1) }
                        .disabled(index == piece.buttons.count - 1)
                    Button("Take Out of Group", systemImage: "arrow.up.forward.square") {
                        session.takeOut(button.id)
                    }
                    Button("Remove from Layout", systemImage: "minus.circle", role: .destructive) {
                        session.remove(id: button.id)
                    }
                }
                .crestMenuActionLabelStyle()
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(Text("More for \(Text(button.part.title))"))
        }
    }

    /// The ways the buttons may share their room, each as a picture of it over
    /// its name, no more to a line than leave the names whole, where there is
    /// more than one, and how they stand where it makes no difference.
    private func arrangements(_ offers: [LayoutSplitOffer]) -> some View {
        BrowserLayoutSettingsSection(title: "Arrangement") {
            if offers.count > 1 {
                LazyVGrid(
                    columns: Array(
                        repeating: GridItem(.flexible(), spacing: CrestSpacing.small),
                        count: min(offers.count, Self.arrangementsPerLine)),
                    spacing: CrestSpacing.small
                ) {
                    ForEach(offers, id: \.split) { offer in
                        BrowserLayoutSplitTile(offer: offer) { session.arrange(piece, as: offer.split) }
                    }
                }
            }
            if let onlyWay {
                Text(onlyWay)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Actions - Joining

    /// The actions no button runs yet, by section, any of which joins the
    /// piece.
    private var joining: some View {
        let sections = session.actions(matching: "").compactMap { section in
            let free = section.actions.filter { $0.placedID == nil }.map { BrowserLayoutPart($0.command) }
            return free.isEmpty ? nil : (section: section.section, parts: free)
        }
        return VStack(alignment: .leading, spacing: CrestSpacing.extraSmall) {
            Menu {
                ForEach(sections, id: \.section) { section in
                    Menu(String(localized: section.section.title), systemImage: section.section.symbol) {
                        ForEach(section.parts, id: \.self) { part in
                            Button(String(localized: part.title), systemImage: part.symbol) {
                                guard let command = part.command else { return }
                                session.join(command, with: piece)
                            }
                        }
                        .crestMenuActionLabelStyle()
                    }
                }
                .crestMenuActionLabelStyle()
            } label: {
                Label("Add Action…", systemImage: "plus")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(sections.isEmpty)
            Text(
                piece.isGroup && piece.buttons.isEmpty
                    ? "Drag a button into the group, or add an action."
                    : "Up to four actions share one place. Another goes beside them."
            )
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
