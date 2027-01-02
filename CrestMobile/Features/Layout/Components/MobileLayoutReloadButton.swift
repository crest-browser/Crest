import SwiftUI

/// Reload, or Stop while the page loads. A page on this device's own network
/// lists the reloads a developer needs when it is held.
struct MobileLayoutReloadButton: View {
    // MARK: - Variables

    let form: MobileLayoutPieceForm
    let context: MobileLayoutPieceContext

    @Environment(\.mobileCommands) private var commands

    var body: some View {
        if form.isSystemDrawn {
            MobileLayoutButton(command: .reloadOrStop, form: form, context: context)
        } else {
            let port = context.navigationPort(running: commands)
            BrowserReloadControl(
                isLoading: port.isLoading(), perform: port.perform,
                canPerform: port.canPerform,
                isEnabled: port.hasActivePage() || context.isArranging,
                reloadControlSize: MobileLayoutButtonLook.size
            )
            .frame(width: MobileLayoutButtonLook.size.width, height: MobileLayoutButtonLook.size.height)
            .contextMenu { if !context.isArranging { menu(port) } }
        }
    }

    // MARK: - Actions - Drawing

    @ViewBuilder private func menu(_ port: BrowserSidebarNavigationPort) -> some View {
        if port.activeURL()?.isLocalDevelopmentAddress == true {
            Section {
                Button(
                    "Reload (Ignore Cache)", systemImage: "arrow.trianglehead.2.clockwise.rotate.90"
                ) { port.perform(.reloadFromOrigin) }
                Button("Clear Site Data and Reload", systemImage: SiteControlAction.clearCookiesAndReload.symbol) {
                    port.perform(.clearSiteCookies)
                }
                .disabled(!port.canPerform(.clearSiteCookies))
            }
            .crestMenuActionLabelStyle()
        }
        MobileLayoutMenuEnding(context: context)
    }
}
