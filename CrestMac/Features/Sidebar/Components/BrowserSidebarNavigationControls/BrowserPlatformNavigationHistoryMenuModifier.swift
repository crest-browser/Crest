import SwiftUI

/// Build history in AppKit when the menu opens so changes to the
/// button's hover state cannot rebuild the rows under the pointer.
struct BrowserPlatformNavigationHistoryMenuModifier: ViewModifier {
    // MARK: - Variables

    let direction: BrowserSidebarNavigationControl
    let port: BrowserSidebarNavigationPort

    @Environment(\.browserWindowCommands) private var windowCommands
    @Environment(\.commandKeysActHere) private var keysActHere

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        content.modifier(
            BrowserNavigationMenuModifier(canOpenOnHold: { listsPages }) {
                CoreAppKitMenu(
                    rows: port.historyMenu(direction.menu), keys: { keys(of: $0.choice) }, choose: port.choose
                )
                .make()
            })
    }

    /// Whether the menu has pages to list, rather than a note that there are
    /// none.
    private var listsPages: Bool {
        port.historyMenu(direction.menu).contains { row in
            if case .menuActionRow(let value) = row, case .historyEntryChoice = value.choice { true } else { false }
        }
    }

    /// The keys that do what a command's row does. Show History's put the
    /// History away while it shows, so its row has none then.
    private func keys(of choice: MenuChoice) -> BrowserShortcut? {
        guard keysActHere, case .menuCommandChoice(let row) = choice, let windowCommands,
            !windowCommands.actions.showsUtility(.history)
        else { return nil }
        return windowCommands.menuKeys(of: row.command)
    }
}
