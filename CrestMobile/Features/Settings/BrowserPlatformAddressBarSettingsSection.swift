import SwiftUI

/// The phone and tablet keep the address where their layout puts it, so they
/// offer no address bar placement.
struct BrowserPlatformAddressBarSettingsSection: View {
    /// Whether this shell draws the section.
    static let isDrawn = false

    var body: some View {
        EmptyView()
    }
}
