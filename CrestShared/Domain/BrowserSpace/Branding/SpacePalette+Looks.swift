import Foundation

/// A preset's colors as SwiftUI draws them, and the core's answers about the
/// look of a Space that takes it.
extension SpacePalette {
    // MARK: - Variables

    var backgroundFill: CrestColorFill { CrestColorFill(background, degrees: degrees) }
    var accentFill: CrestColorFill { CrestColorFill(accent) }

    // MARK: - Actions - Looks

    /// The palette whose colors `branding` wears, or nil for colors of its own.
    static func worn(by branding: SpaceBranding) -> SpacePalette? {
        (try? CrestCore.answer(LookChoices(look: branding, step: nil)))?.wornPalette
    }

    /// `branding` in this palette's colors and texture, keeping its crest,
    /// which wears the colors. A core that cannot answer keeps the look as it
    /// is.
    func applying(to branding: SpaceBranding) -> SpaceBranding {
        let edit = SpaceLookEdit.paletteEdit(PaletteEdit(palette: self))
        return (try? CrestCore.answer(EditedLook(look: branding, lookEdit: edit))) ?? branding
    }
}
