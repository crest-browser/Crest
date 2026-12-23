import SwiftUI

/// The small struck-out eye the layout editor draws over the corner of a
/// button that leaves its row while it can't run, and which the editor always
/// shows.
struct BrowserLayoutEditorHidingMark: ViewModifier {
    // MARK: - Static Variables

    private static let size: CGFloat = 8

    // MARK: - Variables

    let isOn: Bool

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottomTrailing) {
            if isOn {
                Image(systemName: "eye.slash")
                    .font(.system(size: Self.size, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(CrestSpacing.extraSmall / 2)
                    .accessibilityHidden(true)
            }
        }
    }
}
