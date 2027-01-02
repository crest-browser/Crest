import SwiftUI

/// The Library, with the badge its new downloads wear. Held, it lists the
/// Library's views.
struct MobileLayoutLibraryButton: View {
    // MARK: - Variables

    let form: MobileLayoutPieceForm
    let context: MobileLayoutPieceContext

    var body: some View {
        if form == .menu {
            MobileLayoutButton(command: .toggleLibrary, form: form, context: context)
        } else {
            MobileSpaceLibraryButton(
                browser: context.browser, isOpen: context.libraryIsOpen,
                badge: context.browser.shownSpace.flatMap { context.pages.downloadCenter.badge(for: $0.profileID) },
                accent: context.accent, toggle: context.toggleLibrary,
                recordFrame: context.model.navigation.utilityPresentation.recordTriggerFrame,
                ending: MobileLayoutMenuEnding(context: context)
            )
            .modifier(MobileLayoutButtonLook(form: form))
            .disabled(context.spaceIsLocked)
        }
    }
}
