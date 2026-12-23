import SwiftUI

extension SpaceTextTone {
    // MARK: - Variables

    /// The color scheme whose text draws in this tone: light text reads as a
    /// dark scheme.
    var colorScheme: ColorScheme { readsLight ? .dark : .light }
}

/// A Space's paint as a window draws it, in the window's own appearance and
/// under the device's accessibility settings.
extension SpacePaint {
    // MARK: - Actions - Text

    /// The tone the Space's text reads in over a window in `appearance`.
    func tone(over appearance: ColorScheme) -> SpaceTextTone {
        appearance == .dark ? toneInDarkWindow : toneInLightWindow
    }

    /// The scheme the Space's sidebar draws in over a window in `appearance`.
    func colorScheme(over appearance: ColorScheme) -> ColorScheme {
        tone(over: appearance).colorScheme
    }

    // MARK: - Actions - Banner

    /// How strongly the banner's layers draw under the device's settings.
    func bannerOpacity(reducesTransparency: Bool, contrast: ColorSchemeContrast) -> BannerOpacity {
        let increasesContrast = contrast == .increased
        guard
            let opacity = banner.first(where: {
                $0.setting.reducesTransparency == reducesTransparency
                    && $0.setting.increasesContrast == increasesContrast
            })
        else { preconditionFailure("The core paints a banner for each setting.") }
        return opacity
    }
}
