import SwiftUI

/// The hardware keyboard's menus: Crest's commands as the core's
/// `ShortcutMenu`s lay them out, which act on the focused window, or on the
/// app while none has the keyboard. A command shows here where the device
/// offers it, with the title, symbol and keys the core gives it. File and View
/// join the system's own menus.
struct MobileBrowserCommands: Commands {
    // MARK: - Variables

    let shortcuts: BrowserShortcutStore
    let application: MobileApplicationActionPerformer
    @Environment(\.openWindow) private var openWindow
    @FocusedValue(\.mobileCommands) private var focused

    private var commands: MobileCommandActions {
        application.openWindow = openWindow
        return focused ?? MobileCommandActions(performer: application)
    }

    var body: some Commands {
        CommandGroup(after: .newItem) { items(of: .file) }
        // The core's File menu holds Print.
        CommandGroup(replacing: .printItem) {}
        CommandGroup(after: .sidebar) { items(of: .view) }
        menu(.navigate)
        menu(.tabs)
        menu(.spaces)
        menu(.page)
        menu(.develop)
    }

    // MARK: - Actions - Menus

    /// A menu of its own for `menu`, while it has anything to show.
    @CommandsBuilder
    private func menu(_ menu: ShortcutMenu) -> some Commands {
        if menu.groups.joined().contains(where: { commands.reading(of: $0) != nil }) {
            CommandMenu(Text(menu.title)) { items(of: menu) }
        }
    }

    private func items(of menu: ShortcutMenu) -> some View {
        MobileCommandMenuItems(menu: menu, shortcuts: shortcuts, commands: commands)
    }
}

/// The items of one menu, with a separator between its groups. The items
/// follow what the core says of their commands as the window changes.
private struct MobileCommandMenuItems: View {
    // MARK: - Variables

    let menu: ShortcutMenu
    let shortcuts: BrowserShortcutStore
    let commands: MobileCommandActions

    var body: some View {
        let groups = menu.groups
            .map { $0.compactMap { commands.reading(of: $0) } }
            .filter { !$0.isEmpty }
        ForEach(groups.indices, id: \.self) { index in
            if index > groups.startIndex { Divider() }
            ForEach(groups[index], id: \.call.command) { reading in
                item(reading, keys: shortcuts.keyboardShortcut(for: reading.call.command))
                // An item holds one chord, so each other one the command
                // answers to has an item of its own.
                ForEach(shortcuts.alternates(for: reading.call.command), id: \.self) { alternate in
                    item(reading, keys: alternate.keyboardShortcut)
                }
            }
        }
    }

    // MARK: - Actions - Items

    /// The item that runs the command of `reading` on `keys`: checked while
    /// what the command shows is showing, and dimmed while its keys would do
    /// nothing.
    @ViewBuilder
    private func item(_ reading: CommandReading, keys: KeyboardShortcut?) -> some View {
        let run = { commands.perform(reading.call.command) }
        if reading.isOn != nil, reading.title == nil {
            Toggle(isOn: Binding(get: { reading.isMarked }, set: { _ in run() })) { label(reading) }
                .keyboardShortcut(keys)
                .disabled(!reading.answersKeys)
        } else {
            Button(action: run) { label(reading) }
                .keyboardShortcut(keys)
                .disabled(!reading.answersKeys)
        }
    }

    private func label(_ reading: CommandReading) -> some View {
        Label {
            Text(verbatim: reading.menuTitle)
        } icon: {
            Image(systemName: reading.call.command.symbol)
        }
    }
}
