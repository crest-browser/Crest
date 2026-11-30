import SwiftUI

/// How a shell's windows bring up a sidebar row's preview card. Appearance's
/// Previews section, which turns the cards off, is named after the same way
/// on each platform.
@MainActor
struct BrowserTabPreviewHosting {
    // MARK: - Static Variables

    /// A pointer resting on a row, as on the Mac.
    static let hover = BrowserTabPreviewHosting(name: "hover")
    /// A pointer resting on a row, or a finger holding it, as on an iPhone or
    /// iPad.
    static let hoverAndHold = BrowserTabPreviewHosting(name: "hoverAndHold")

    // MARK: - Variables

    let name: String
}

extension EnvironmentValues {
    /// How the app's windows bring up a sidebar row's preview card, so its
    /// settings offer to turn the cards off, or nil where they draw none.
    @Entry var browserTabPreviewHosting: BrowserTabPreviewHosting? = nil
}
