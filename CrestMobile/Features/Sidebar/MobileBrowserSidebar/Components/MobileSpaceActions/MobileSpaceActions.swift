import SwiftUI

/// The Space's own controls in one floating capsule, after any controls
/// `leading` puts in front of them and before any `trailing` puts after them.
/// Offered less than its ideal width, it narrows its buttons to fit.
struct MobileSpaceActions<Leading: View, Trailing: View>: View {
    let browser: BrowserStore
    let pages: MobileBrowserPageStore
    let configuration: MobileSpaceActionsConfiguration
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 0) {
            leading
            MobileSpaceActionButtons(
                browser: browser,
                pages: pages,
                configuration: configuration
            )
            trailing
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MobileSpaceUtilityButtonLabel.capsuleButtonStyle)
        .controlSize(.large)
        .padding(CrestSpacing.extraSmall)
        .glassEffect(.regular, in: .capsule)
    }
}

extension MobileSpaceActions where Leading == EmptyView, Trailing == EmptyView {
    init(
        browser: BrowserStore,
        pages: MobileBrowserPageStore,
        configuration: MobileSpaceActionsConfiguration
    ) {
        self.init(
            browser: browser, pages: pages, configuration: configuration, leading: { EmptyView() },
            trailing: { EmptyView() })
    }
}
