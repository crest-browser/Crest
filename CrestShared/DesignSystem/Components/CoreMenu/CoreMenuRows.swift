import SwiftUI

/// The rows of a menu the core answered, for a `Menu` or a `contextMenu`: each
/// with its icon and the keys that do the same, submenus included. The core says what each row is and
/// whether it is enabled; choosing one hands its choice to `choose`.
struct CoreMenuRows: View {
    // MARK: - Variables

    let rows: [MenuRow]
    /// The Space a choice leads to, whose crest its row draws.
    let space: (MenuChoice) -> BrowserSpaceIdentity?
    let choose: (MenuChoice) -> Void

    // MARK: - Actions - Presentation

    var body: some View {
        // Rows have no identity of their own: an answer is drawn whole, in the core's order.
        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
            drawn(row)
        }
        .crestMenuActionLabelStyle()
    }

    // MARK: - Actions - Rows

    @ViewBuilder private func drawn(_ row: MenuRow) -> some View {
        switch row {
        case .menuActionRow(let value): action(value)
        case .menuNoteRow(let value): note(value)
        case .menuSectionHeaderRow(let value): Section(value.title) {}
        case .menuSeparatorRow: Divider()
        case .menuSubmenuRow(let value): submenu(value)
        case .menuToggleRow(let value): toggle(value)
        }
    }

    private func action(_ value: MenuActionRow) -> some View {
        Button(role: value.isDestructive ? .destructive : nil) {
            choose(value.choice)
        } label: {
            value.icon.drawn(by: CoreMenuLabel(title: value.title, space: space(value.choice)))
        }
        .menuKeys(value.keys)
        .disabled(!value.isEnabled)
    }

    private func note(_ value: MenuNoteRow) -> some View {
        Button {
        } label: {
            value.icon.drawn(by: CoreMenuLabel(title: value.title, space: nil))
        }
        .disabled(true)
    }

    private func submenu(_ value: MenuSubmenuRow) -> some View {
        Menu {
            CoreMenuRows(rows: value.items, space: space, choose: choose)
        } label: {
            value.icon.drawn(by: CoreMenuLabel(title: value.title, space: nil))
        }
        .tint(.primary)
        .disabled(!value.isEnabled)
    }

    private func toggle(_ value: MenuToggleRow) -> some View {
        Toggle(isOn: Binding(get: { value.isChecked }, set: { _ in choose(value.choice) })) {
            value.icon.drawn(by: CoreMenuLabel(title: value.title, space: space(value.choice)))
        }
        .menuKeys(value.keys)
        .disabled(!value.isEnabled)
    }
}
