import Foundation

/// The core's edits to a look, and what its appearance page shows for one.
extension SpaceBranding {
    // MARK: - Static Variables

    private static let choiceAnswers = CoreAnswerTable<LookChoices>(capacity: 16)

    // MARK: - Variables

    /// What the look has chosen, as the core reads it, without a gallery.
    var choices: LookChoicesAnswer { Self.choiceAnswers.answer(to: LookChoices(look: self, step: nil)) }

    // MARK: - Actions - Editing

    /// This look with `edit` applied, as a Space keeps it. A core that cannot
    /// answer keeps the look as it is.
    func edited(by edit: SpaceLookEdit) -> SpaceBranding {
        (try? CrestCore.answer(EditedLook(look: self, lookEdit: edit))) ?? self
    }
}

extension LookChoices: Hashable {
    func hash(into hasher: inout Hasher) {
        hasher.combine(look)
        hasher.combine(step)
    }
}
