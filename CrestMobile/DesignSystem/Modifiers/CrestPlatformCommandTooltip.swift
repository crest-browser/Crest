import SwiftUI

/// The iPhone and iPad show the control's name in the system's own tooltip,
/// without keys, since a person can't set them there.
struct CrestPlatformCommandTooltip: ViewModifier {
    let tooltip: CrestTooltip

    func body(content: Content) -> some View {
        content.help(Text(verbatim: tooltip.title))
    }
}
