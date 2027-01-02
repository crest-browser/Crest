/// A section keeps its identity across answers as the rows inside it change.
extension PaletteRankedGroup: Identifiable {
    // MARK: - Variables

    var id: PaletteSection { section }
}

extension PaletteRankedRow {
    // MARK: - Actions - Selection

    /// The opening for the held keys, or the primary move when no alternate matches.
    func choice(for modifiers: ShortcutModifiers) -> PaletteKeyChoice {
        alternates.first { $0.modifiers == modifiers } ?? primary
    }
}
