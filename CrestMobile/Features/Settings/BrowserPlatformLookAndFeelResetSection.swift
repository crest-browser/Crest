import SwiftUI
import UIKit

/// Touch's Reset All: the core's appearance choices, plus the Home Screen icon.
struct BrowserPlatformLookAndFeelResetSection: View {
    let resetAppearance: () -> Void

    @State private var confirmsReset = false

    var body: some View {
        Section {
            HStack {
                Spacer()
                Button("Reset All…") { confirmsReset = true }
                    .accessibilityIdentifier("reset-look-and-feel")
            }
            .crestFormRowButtons()
            .confirmationDialog(
                "Reset all Look and Feel settings?",
                isPresented: $confirmsReset,
                titleVisibility: .visible
            ) {
                Button("Reset All", role: .destructive, action: reset)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Window, tab, address field, folder, and app icon choices return to their defaults.")
            }
        } footer: {
            CrestFormFootnote("Applies to every Space on this device. Doesn’t sync.")
        }
    }

    private func reset() {
        resetAppearance()
        guard UIApplication.shared.alternateIconName != nil else { return }
        Task { @MainActor in
            guard (try? await UIApplication.shared.setAlternateIconName(nil)) != nil else { return }
            NotificationCenter.default.post(name: BrowserPlatformCurrentAppIcon.didChange, object: nil)
        }
    }
}
