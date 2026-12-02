import SwiftUI
import UIKit

/// Touch's Reset All: the shared choices, plus Space page motion and the Home
/// Screen icon.
struct BrowserPlatformLookAndFeelResetSection: View {

    var resetAppearance: (() -> Void)? = nil

    var body: some View {
        BrowserLookAndFeelResetFooter(resetAppearance: resetAppearance) {
            BrowserDeviceAppearanceStore.shared.animatesSpacePages = SpacePageMotionPreference.defaultValue
            guard UIApplication.shared.alternateIconName != nil else { return }
            Task { @MainActor in
                guard (try? await UIApplication.shared.setAlternateIconName(nil)) != nil else { return }
                NotificationCenter.default.post(name: BrowserPlatformCurrentAppIcon.didChange, object: nil)
            }
        }
    }
}
