import SwiftUI

/// Inks a folder's heading in a bar with its color as it reads on what the
/// heading stands on, as the sidebar's folder titles wear it. It stands inside
/// the chip's surface, which decides whether that is light or dark while the
/// folder is selected.
struct BrowserLayoutFolderHeadingInk: ViewModifier {
    // MARK: - Variables

    let color: BrandColor

    @Environment(\.colorScheme) private var colorScheme

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        content.foregroundStyle(color.folderTitleColor(onDarkBackground: colorScheme == .dark).color)
    }
}
