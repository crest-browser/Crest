import SwiftUI

/// A button offered by the core's Setup walk.
struct BrowserSetupWalkButton: View {
    // MARK: - Variables

    let offered: SetupOfferedButton
    let press: () -> Void

    // MARK: - Actions - Drawing

    var body: some View {
        Button(action: press) {
            if let symbol = offered.button.symbol {
                Label {
                    Text(offered.button.title)
                } icon: {
                    Image(systemName: symbol)
                }
            } else {
                Text(offered.button.title)
            }
        }
        .disabled(!offered.isEnabled)
        .accessibilityIdentifier(offered.button.accessibilityIdentifier)
    }
}
