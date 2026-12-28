import SwiftUI

/// The hardware keyboard's menus: Crest's commands as the core's
/// `ShortcutMenu`s lay them out, which act on the focused window. A command
/// shows here once the platform runs it, with the title, symbol and keys the
/// core gives it. File and View join the system's own menus.
struct MobileBrowserCommands: Commands {
    // MARK: - Variables

    let shortcuts: BrowserShortcutStore
    @Environment(\.openWindow) private var openWindow
    @FocusedValue(\.mobileBrowserCommandContext) private var context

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
        if !groups(of: menu).isEmpty {
            CommandMenu(Text(menu.title)) { items(of: menu) }
        }
    }

    /// `menu`'s commands, with a separator between its groups.
    private func items(of menu: ShortcutMenu) -> some View {
        let groups = groups(of: menu)
        return ForEach(groups.indices, id: \.self) { index in
            if index > groups.startIndex { Divider() }
            ForEach(groups[index], id: \.self) { command in
                item(command, keys: shortcuts.keyboardShortcut(for: command))
                // An item holds one chord, so each other one the command
                // answers to has an item of its own.
                ForEach(shortcuts.alternates(for: command), id: \.self) { alternate in
                    item(command, keys: alternate.keyboardShortcut)
                }
            }
        }
    }

    /// The groups of `menu` with what the platform runs and the device
    /// offers, without those left empty.
    private func groups(of menu: ShortcutMenu) -> [[BrowserCommand]] {
        menu.groups.map { $0.filter(shows) }.filter { !$0.isEmpty }
    }

    private func shows(_ command: BrowserCommand) -> Bool {
        MobileBrowserCommand.bindsKeys(of: command)
            && (context?.isOffered(command) ?? command.platforms.contains(.current))
    }

    // MARK: - Actions - Items

    /// The item that runs `command` on `keys`: checked while what the command
    /// shows is showing, for one that says so, and enabled while the window
    /// can run it.
    @ViewBuilder
    private func item(_ command: BrowserCommand, keys: KeyboardShortcut?) -> some View {
        if let isOn = MobileBrowserCommand.of(command)?.isOn {
            Toggle(isOn: Binding(get: { context.map(isOn) == true }, set: { _ in run(command) })) {
                label(command)
            }
            .keyboardShortcut(keys)
            .disabled(!canRun(command))
        } else {
            Button(action: { run(command) }, label: { label(command) })
                .keyboardShortcut(keys)
                .disabled(!canRun(command))
        }
    }

    private func label(_ command: BrowserCommand) -> some View {
        Label {
            Text(MobileBrowserCommand.of(command)?.menuTitle(context) ?? command.menuTitle ?? command.title)
        } icon: {
            Image(systemName: command.symbol)
        }
    }

    /// New Window needs no window to run in; everything else acts on one.
    private func canRun(_ command: BrowserCommand) -> Bool {
        command == .newWindow || context?.canPerform(command) == true
    }

    private func run(_ command: BrowserCommand) {
        guard command != .newWindow else { return openWindow(value: MobileWindowRequest()) }
        context?.perform(command)
    }
}
