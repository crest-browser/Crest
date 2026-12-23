import SwiftUI

extension View {
    /// Says what this control does as the pointer rests on it: `command`'s
    /// title, or `title` where the control names itself otherwise, `reason` on
    /// a second line, such as why the control is off now, and the keys the
    /// person runs the command by, as they are now.
    ///
    /// Apply it outside `disabled`, so a control that is off can say why. On
    /// the Mac it takes the place of `help`, so a control never wears both.
    /// Assistive technology hears the reason and the keys after the control's
    /// own label, which already says the title.
    func commandHelp(
        _ command: BrowserCommand, titled title: String? = nil, reason: String? = nil
    ) -> some View {
        modifier(CrestCommandHelp(command: command, title: title, reason: reason))
    }
}

/// What a tooltip says.
struct CrestTooltip: Equatable {
    // MARK: - Variables

    let title: String
    /// The line under the title, or nil for a tooltip of one line.
    let reason: String?
    let caps: [KeyCap]

    // MARK: - Actions - Accessibility

    /// What assistive technology hears after the control's own label.
    func spokenHint(locale: Locale) -> String {
        [reason ?? "", caps.spokenDescription(locale: locale)].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// Names a command with the keys it has now, so no control can show keys of
/// its own.
private struct CrestCommandHelp: ViewModifier {
    // MARK: - Variables

    let command: BrowserCommand
    let title: String?
    let reason: String?

    @Environment(\.browserShortcuts) private var shortcuts
    @Environment(\.locale) private var locale

    // MARK: - Actions - Drawing

    func body(content: Content) -> some View {
        content.modifier(
            CrestPlatformCommandTooltip(
                tooltip: CrestTooltip(
                    title: title ?? command.title(locale: locale), reason: reason,
                    caps: shortcuts?.keyCaps(for: command) ?? [])))
    }
}

// MARK: - Environment

extension EnvironmentValues {
    /// The keys the person set for every command, which tooltips show; nil
    /// where nothing runs commands by keys.
    @Entry var browserShortcuts: BrowserShortcutStore?
}
